# PriME-Deal: Private Matchmaking and Auditable Fair Exchange for Web Data Trading

This repository contains the prototype implementation and measurement data for
PriME-Deal. It covers:

- the off-chain cryptographic protocol on BN254 and SS512 (Python + Charm-Crypto),
- the Circom/Groth16 zero-knowledge proof benchmark,
- the Solidity/Hardhat contract and per-function gas benchmark,
- the baseline comparison data reported in the paper.

The seller encodes a hidden threshold policy into an OKVS with masked Shamir
shares and a Bloom-filter hint; the buyer reconstructs a one-time secret token
locally and proves compliance in zero knowledge. OKVS and the Bloom filter are
auxiliary matching structures used by the buyer to locate candidate attributes
and shares. Fair exchange splits the file key into a token-derived part and an
on-chain escrowed part, with a collateralized reveal and an on-chain audit.

## Repository layout

```text
src/
  protocol/        prime_deal_bn254.py, prime_deal_ss512.py
  benchmarks/      seller_bench.py, prime_deal_buyer_bench.py,
                   prime_deal_buyer_extended.py, micro_bench.py
  zkp/             prime_deal_ZKP_bn254.py
    agg_test/      aggregated-public-input circuit and proof used by the gas benchmark
    circuits/      representative arithmetic-circuit artifacts (n_b=100,m=20 and n_b=200,m=50)
  contracts/       PriMEDealFull.sol, PriMEDealAgg.sol, Verifier_agg.sol, Hardhat config
scripts/           measure_gas.js, measure_minimal_gas.js
results/
  offchain/        seller publish, buyer reconstruction, false-positive data (BN254/SS512)
  comparison/      Fuzzy IB-ME and PSME baseline data
  zkp/             prove/verify timings for the arithmetic circuit; aggregated circuit proof
  contract_gas/    per-function gas measurements (JSON and CSV)
  paper_tables/    CSV table mapping reported numbers to result files
```

## Environment

- Python 3.6.13, Charm-Crypto 0.50 (conda environment)
- Node.js 22.x, npm; Circom 2.2.3; snarkjs 0.7.6; circomlib 2.0.5; Hardhat 2.19.0
- Solidity 0.8.20 with `viaIR: true`
- CPU: Intel Core i7-11700 (2.50 GHz, 16 cores), 32 GB RAM; Ubuntu 20.04/22.04
- Pairing curve: BN254 (Type-3 asymmetric pairing), matching Ethereum precompiles

Install Node dependencies from the repository root:

```bash
npm install
```

Python scripts use the `charm` environment and the packages in `requirements.txt`.

## Results and paper mapping

The values in `results/` are the measurements reported in the paper. The table
below maps each result file to the corresponding paper item.

| Result | File |
|---|---|
| Seller publishing time vs. policy size (BN254) | `results/offchain/buyer_seller_full_bn254.txt` |
| Buyer reconstruction time, filter on/off, scalability and false-positive table | `results/offchain/buyer_extended_bn254.txt`, `results/offchain/buyer_seller_full_bn254.txt` |
| SS512 comparison | `results/offchain/ss512_comparison.txt` |
| Fuzzy IB-ME baseline comparison | `results/comparison/fuzzy_ibme_comparison_ss512.csv`, `results/comparison/fuzzy_ibme_comparison_ss512_full.txt` |
| PSME baseline | `results/comparison/psme_comparison.txt` |
| ZKP prove/verify timings (arithmetic circuit) | `results/zkp/legacy_arithmetic_prove_verify.csv` |
| Per-function contract gas | `results/contract_gas/gas_measurements.csv` |
| Paper-number summary | `results/paper_tables/paper_numbers.csv` |

### Off-chain benchmark (BN254)

Selected values reported in the paper:

- Seller publish: 50 -> 868.30 ms, 200 -> 3458.38 ms, 500 -> 8760.49 ms.
- Buyer reconstruction: (50,5,3) -> 1126.92 ms; (200,20,5) -> 8289.82 ms;
  (500,20,5) -> 21672.46 ms.
- Fuzzy IB-ME comparison: n_b=500 encryption 690890.91 ms, decryption 44.59 ms.
- False-positive stress table: `results/offchain/buyer_extended_bn254.txt`.

### ZKP benchmark

The ZKP benchmark in `results/zkp/legacy_arithmetic_prove_verify.csv` corresponds
to the arithmetic compliance circuit that checks attribute membership and share
arithmetic. For the two representative configurations shipped in
`src/zkp/circuits/`:

- `buyer_nb100_tb5_m20`: 310 R1CS constraints, 14 public inputs, 148 private inputs.
- `buyer_nb200_tb5_m50`: 760 R1CS constraints, 14 public inputs, 278 private inputs.

Pairing, credential and tag checks are performed outside the circuit in the
Charm layer for these timings. The aggregated circuit in `src/zkp/agg_test/`
exposes one Poseidon public output for the 14 statement signals and has
1,296 R1CS constraints, one public output and 162 private inputs; snarkjs CLI
proving/verification is about 0.54 s / 0.42 s.

### Contract gas benchmark

All values are absolute gas units (1,000,000 gas = 1M gas), measured on a local
Hardhat EVM with a real Groth16 proof and the aggregated one-public-input verifier.

Full state machine (`PriMEDealFull.sol`):

| Function | Gas |
|---|---:|
| `list` | 180,733 |
| `buy` (valid proof) | 319,435 |
| `reveal` | 253,326 |
| `challengeRequest` | 31,671 |
| `challenge` (audit + decapsulation + block proofs) | 626,721 |
| `settle` | 47,869 |
| `reclaim` | 45,589 |

Minimal one-proof contract (`PriMEDealAgg.sol`, packed storage):

| Metric | Gas |
|---|---:|
| `list` | 67,781 |
| `buy` (valid proof) | 234,240 |
| `verifyProof` (estimate) | 214,347 |

Invalid proofs revert, and a valid `buy` updates the purchase state and emits the
corresponding event. The normal purchase path is therefore about 0.23-0.32M gas
(under 1.1% of a 30M block gas limit).

## Reproduction

### Off-chain protocol / benchmarks

```bash
conda activate charm
python src/protocol/prime_deal_bn254.py
python src/benchmarks/seller_bench.py
python src/benchmarks/prime_deal_buyer_bench.py
python src/benchmarks/prime_deal_buyer_extended.py
```

### ZKP benchmark

Install `circom` 2.2.3 and the npm dependencies from the repository root, then:

```bash
python src/zkp/prime_deal_ZKP_bn254.py
```

Generated circuit artifacts are written under `src/zkp/outputs/`, and the timing
CSV is written to `results/zkp/performance_reproduced.csv`. The script supports
the sweep configurations listed in its source; the shipped CSV contains the full
paper sweep.

To regenerate the aggregated circuit proof used by the gas benchmark, from the
repository root with `circom` and `snarkjs` installed:

```bash
circom src/zkp/agg_test/buyer_agg.circom --r1cs --wasm --sym -l node_modules -o src/zkp/agg_test
# use a Powers-of-Tau file (size 14) and run snarkjs groth16 setup/contribute/prove
```

### Contract gas benchmark

```bash
npm install
cd src/contracts
npx hardhat compile
npx hardhat run ../../scripts/measure_gas.js
npx hardhat run ../../scripts/measure_minimal_gas.js
```

The scripts print the per-function gas as JSON. The shipped result CSV/JSON files
were produced with the provided proof in `src/zkp/agg_test/`.

## Prototype scope and limitations

- `PriMEDealFull.sol` is a prototype state-machine contract for per-function gas
  measurement. It verifies the aggregated Groth16 proof in every proof-bearing
  function; production Merkle-proof verification, collateral accounting, and
  the full credential/tag/pairing compliance relation are not yet implemented.
- The ZKP benchmark circuits in `src/zkp/` measure the arithmetic
  attribute-membership/share relation; credential, tag, and pairing checks are
  performed off-circuit in the Charm layer. The full in-circuit pairing relation
  remains future work.
- OKVS and the Bloom filter are auxiliary matching structures; the off-chain
  OKVS benchmark uses the dictionary-based simulator.
