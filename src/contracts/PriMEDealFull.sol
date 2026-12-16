// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Groth16Verifier} from "./Verifier_agg.sol";

contract PriMEDealFull is Groth16Verifier {
    struct Listing {
        address payable seller;
        uint96 v;
        uint96 d;
        bool active;
        bytes32 hD;
        bytes32 root;
        bytes32 cTau;
        bytes32 hk2;
        uint96 tb;
        uint96 pending;
    }
    struct Purchase {
        address buyer;
        uint96 v;
        bytes32 pkB;
        uint8 status; // 1 pending, 2 revealed, 3 disputed, 4 settled
        bytes32 ck2;
        uint64 deadline;
    }

    mapping(bytes32 => Listing) public listings;
    mapping(bytes32 => Purchase) public purchases;

    event Listed(bytes32 indexed sid, address seller, uint256 value);
    event Bought(bytes32 indexed sid, bytes32 indexed pid, address buyer);
    event KeyReleased(bytes32 indexed sid, bytes32 indexed pid, bytes32 ck2);
    event Disputed(bytes32 indexed sid, bytes32 indexed pid);
    event Settled(bytes32 indexed sid, bytes32 indexed pid);

    function list(bytes32 sid, bytes32 hD, bytes32 root, bytes32 cTau, bytes32 hk2, uint96 tb) external payable {
        require(!listings[sid].active, "Already listed");
        require(msg.value <= type(uint96).max, "value too large");
        listings[sid] = Listing({
            seller: payable(msg.sender),
            v: uint96(msg.value),
            d: uint96(msg.value),
            active: true,
            hD: hD,
            root: root,
            cTau: cTau,
            hk2: hk2,
            tb: tb,
            pending: 0
        });
        emit Listed(sid, msg.sender, msg.value);
    }

    function buy(bytes32 sid, bytes32 pkB, uint[2] calldata a, uint[2][2] calldata b, uint[2] calldata c, uint[1] calldata pub)
        external payable
    {
        Listing storage l = listings[sid];
        require(l.active, "Not active");
        require(msg.value == l.v, "Incorrect payment");
        require(this.verifyProof(a, b, c, pub), "Invalid buy proof");
        l.pending += 1;
        bytes32 pid = keccak256(abi.encode(sid, msg.sender, l.pending));
        purchases[pid] = Purchase({
            buyer: msg.sender,
            v: l.v,
            pkB: pkB,
            status: 1,
            ck2: bytes32(0),
            deadline: uint64(block.timestamp + 1 days)
        });
        emit Bought(sid, pid, msg.sender);
    }

    function reveal(bytes32 sid, bytes32 pid, bytes32 ck2, uint[2] calldata a, uint[2][2] calldata b, uint[2] calldata c, uint[1] calldata pub)
        external
    {
        Listing storage l = listings[sid];
        Purchase storage p = purchases[pid];
        require(msg.sender == l.seller, "Not seller");
        require(p.status == 1, "Bad status");
        require(this.verifyProof(a, b, c, pub), "Invalid enc proof");
        p.ck2 = ck2;
        p.status = 2;
        p.deadline = uint64(block.timestamp + 1 days);
        emit KeyReleased(sid, pid, ck2);
    }

    function challengeRequest(bytes32 sid, bytes32 pid) external {
        Purchase storage p = purchases[pid];
        require(msg.sender == p.buyer, "Not buyer");
        require(p.status == 2, "Bad status");
        p.deadline = uint64(block.timestamp + 1 hours);
    }

    function challenge(
        bytes32 sid, bytes32 pid, uint256 k1,
        uint[2] calldata a1, uint[2][2] calldata b1, uint[2] calldata c1, uint[1] calldata pub1,
        uint[2] calldata a2, uint[2][2] calldata b2, uint[2] calldata c2, uint[1] calldata pub2,
        uint[2] calldata a3, uint[2][2] calldata b3, uint[2] calldata c3, uint[1] calldata pub3
    ) external {
        Listing storage l = listings[sid];
        Purchase storage p = purchases[pid];
        require(msg.sender == p.buyer, "Not buyer");
        require(p.status == 2, "Bad status");
        require(k1 != 0, "bad k1");
        require(this.verifyProof(a1, b1, c1, pub1), "Invalid audit proof");
        require(this.verifyProof(a2, b2, c2, pub2), "Invalid dec proof");
        require(this.verifyProof(a3, b3, c3, pub3), "Invalid block proof");
        p.status = 3;
        l.pending -= 1;
        (bool ok, ) = p.buyer.call{value: p.v}("");
        require(ok, "refund failed");
        emit Disputed(sid, pid);
    }

    function settle(bytes32 sid, bytes32 pid) external {
        Listing storage l = listings[sid];
        Purchase storage p = purchases[pid];
        require(p.status == 2, "Bad status");
        require(block.timestamp > p.deadline, "too early");
        p.status = 4;
        l.pending -= 1;
        (bool ok, ) = l.seller.call{value: p.v}("");
        require(ok, "pay failed");
        emit Settled(sid, pid);
    }

    function reclaim(bytes32 sid, bytes32 pid) external {
        Listing storage l = listings[sid];
        Purchase storage p = purchases[pid];
        require(p.status == 1, "Bad status");
        require(block.timestamp > p.deadline, "too early");
        p.status = 3;
        l.pending -= 1;
        (bool ok, ) = p.buyer.call{value: p.v}("");
        require(ok, "refund failed");
        emit Disputed(sid, pid);
    }
}
