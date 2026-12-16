
const hre = require("hardhat");
const fs = require("fs"), path = require("path");
async function main() {
  const [seller, buyer] = await hre.ethers.getSigners();
  const F = await hre.ethers.getContractFactory("PriMEDealFull");
  const contract = await F.deploy(); await contract.deployed();
  const dir = path.join(__dirname, "../src/zkp/agg_test");
  const proof = JSON.parse(fs.readFileSync(path.join(dir, "proof.json"), "utf8"));
  const pub = JSON.parse(fs.readFileSync(path.join(dir, "public.json"), "utf8"));
  const a = [proof.pi_a[0], proof.pi_a[1]];
  const b = [[proof.pi_b[0][1], proof.pi_b[0][0]], [proof.pi_b[1][1], proof.pi_b[1][0]]];
  const cc = [proof.pi_c[0], proof.pi_c[1]];
  const value = hre.ethers.utils.parseEther("0.1");
  const b32 = hre.ethers.utils.formatBytes32String("x");
  const out = {};

  let sid = hre.ethers.utils.formatBytes32String("trade_gas");
  let tx = await contract.connect(seller).list(sid, b32, b32, b32, b32, 5, { value });
  out.list = (await tx.wait()).gasUsed.toString();

  tx = await contract.connect(buyer).buy(sid, b32, a, b, cc, pub, { value });
  let r = await tx.wait(); out.buy = r.gasUsed.toString();
  const pid = r.logs.map(l => { try { return contract.interface.parseLog(l); } catch(e) { return null; } }).filter(Boolean).find(x => x.name === "Bought").args.pid;

  tx = await contract.connect(seller).reveal(sid, pid, b32, a, b, cc, pub);
  out.reveal = (await tx.wait()).gasUsed.toString();

  tx = await contract.connect(buyer).challengeRequest(sid, pid);
  out.challengeRequest = (await tx.wait()).gasUsed.toString();

  tx = await contract.connect(buyer).challenge(sid, pid, 123, a, b, cc, pub, a, b, cc, pub, a, b, cc, pub);
  out.challenge_3_proofs = (await tx.wait()).gasUsed.toString();

  // settle path
  let sid2 = hre.ethers.utils.formatBytes32String("trade_settle");
  await (await contract.connect(seller).list(sid2, b32, b32, b32, b32, 5, { value })).wait();
  r = await (await contract.connect(buyer).buy(sid2, b32, a, b, cc, pub, { value })).wait();
  const pid2 = r.logs.map(l => { try { return contract.interface.parseLog(l); } catch(e) { return null; } }).filter(Boolean).find(x => x.name === "Bought").args.pid;
  await (await contract.connect(seller).reveal(sid2, pid2, b32, a, b, cc, pub)).wait();
  await hre.network.provider.send("evm_increaseTime", [2 * 86400]);
  await hre.network.provider.send("evm_mine");
  tx = await contract.connect(seller).settle(sid2, pid2);
  out.settle = (await tx.wait()).gasUsed.toString();

  // reclaim path
  let sid3 = hre.ethers.utils.formatBytes32String("trade_reclaim");
  await (await contract.connect(seller).list(sid3, b32, b32, b32, b32, 5, { value })).wait();
  r = await (await contract.connect(buyer).buy(sid3, b32, a, b, cc, pub, { value })).wait();
  const pid3 = r.logs.map(l => { try { return contract.interface.parseLog(l); } catch(e) { return null; } }).filter(Boolean).find(x => x.name === "Bought").args.pid;
  await hre.network.provider.send("evm_increaseTime", [2 * 86400]);
  await hre.network.provider.send("evm_mine");
  tx = await contract.connect(buyer).reclaim(sid3, pid3);
  out.reclaim = (await tx.wait()).gasUsed.toString();

  console.log(JSON.stringify(out, null, 2));
}
main().catch(e => { console.error(e); process.exit(1); });
