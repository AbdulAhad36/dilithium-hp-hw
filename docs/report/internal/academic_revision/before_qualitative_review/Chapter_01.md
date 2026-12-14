# Introduction and Motivation

A signature on a software release may be generated once and checked by every device that receives it. The signing key can remain with the publisher while each device holds only the public key needed for verification. The cost of checking a signature therefore falls on a much wider range of processors than the cost of producing it. A release manifest, for example, can carry a signed description of the intended device and a digest of the firmware image [1].

The transition to the Module Lattice Based Digital Signature Algorithm (ML-DSA) changes the work on both sides of this exchange. Each operation involves hundreds of coefficients at a time. Some calculations can proceed in parallel, while others must wait for a particular sequence of bytes or for a complete polynomial. Even for a fixed message length, a signer may repeat much of the calculation before returning a signature [2].

This thesis investigates how a field programmable gate array (FPGA) can reduce the time required for these operations. The central problem is to keep the arithmetic units supplied with data while key generation, signing and verification share the same hardware. The design must also reproduce the specified byte sequences and reject invalid signatures. Both requirements influence the organisation of the accelerator.

## Security services in computing systems

A communication protocol may need to establish a secret, conceal the contents of a session and authenticate the parties involved. In trusted computing, a verifier may instead require signed evidence of the software state of a remote system. The distinction matters because the party authorised to check a message need not have the authority to create one.

### Shared secrets, hashes and authentication codes

The Advanced Encryption Standard (AES) defines a block cipher under a shared secret key [3]. A system uses the cipher in a suitable mode to protect data. The same underlying cipher can also serve a different purpose. The Cipher based Message Authentication Code (CMAC) produces a tag that a recipient can recompute using a shared key [4]. Any recipient able to compute that tag can also produce a tag for another message.

A cryptographic hash such as SHA3-256 maps a message of variable length to a digest of 256 bits [5]. A digest allows a receiver to check a large object against a short, trusted value. If an adversary can replace both the object and its digest, the comparison alone provides no evidence of origin. Signing a manifest that contains the digest protects the association between the two.

### Public keys, signatures and key establishment

A public key scheme assigns different operations to the two members of a key pair. In a key encapsulation mechanism (KEM), the sender uses the recipient’s public key to produce a shared secret and a ciphertext. The recipient uses the private key to recover the secret from the ciphertext. A communication protocol can derive traffic keys from that secret [6].

In a signature scheme the holder of the private key signs a message. Other parties use the corresponding public key to check the signature against that message. This check is meaningful only when the verifier has a trustworthy association between the public key and the claimed signer. RSA and the Elliptic Curve Digital Signature Algorithm (ECDSA) are established examples [7]. A signature permits public verification even when the message itself is public.

## The quantum threat to conventional cryptography

The difficulty of recovering a private key depends on the mathematical structure of the scheme. Factoring the public RSA modulus reveals the information required to derive the private exponent. For ECDSA, recovering the secret scalar from the public curve point is a discrete logarithm problem. Shor showed that a quantum computer could solve factoring and discrete logarithms in time polynomial in the input length [8]. With the recovered signing key, an adversary could sign new messages that satisfy the ordinary verification procedure.

The implication for a symmetric cipher is different. For an ideal search over N candidates with one solution, Grover’s algorithm requires on the order of √N queries [9]. An exhaustive search over b key bits therefore has an ideal quantum query cost of order √(2ᵇ). Each query requires a coherent implementation of the key test. The query count alone gives neither the required circuit size nor the elapsed attack time.

These results describe algorithms under assumptions about the available quantum computer. They do not demonstrate practical recovery of deployed cryptographic keys. The incentive to migrate comes from the time required to replace algorithms, distribute trusted keys and update systems that may remain in service for years [10].

## Post quantum cryptographic standards

The US National Institute of Standards and Technology (NIST) invited proposals in December 2016. Following several rounds of public evaluation, NIST announced its first selections in July 2022. Three Federal Information Processing Standards (FIPS) followed on 13 August 2024 [11]–[13]. Their functions differ, and all three draw on earlier work on cryptographic hashing.

### FIPS 202 – SHA-3 and SHAKE (Keccak)

Published in August 2015, FIPS 202 defines four SHA-3 hash functions and two extendable output functions, SHAKE128 and SHAKE256 [5]. SHAKE allows a caller to request further output from the same computation. In ML-DSA this property allows a short seed to specify a much larger collection of polynomial coefficients. If a candidate coefficient is unsuitable, generation can continue until enough values have been accepted.

### FIPS 203 – ML-KEM (CRYSTALS-Kyber)

ML-KEM addresses key establishment. Its three parameter sets, ML-KEM-512, ML-KEM-768 and ML-KEM-1024, produce a shared secret of 32 bytes. Their public key and ciphertext lengths differ. During decapsulation, the recipient checks the consistency of the ciphertext and selects a fallback secret if that check fails [6]. The output is key material for the protocol. Authentication of the peer still requires a suitable protocol mechanism.

### FIPS 204 – ML-DSA (CRYSTALS-Dilithium)

ML-DSA specifies key generation, signing and verification. A short public seed determines a matrix of polynomials. The signer uses this matrix with private polynomials and a different mask for each signing attempt. The verifier reconstructs a related calculation from the public key, the message and the signature. A match between the reconstructed and received challenge digests is one of the conditions for acceptance [2].

The three parameter sets retain the same polynomial length and coefficient modulus. Larger sets change the number of polynomials and several bounds. A hardware implementation can therefore reuse the arithmetic datapath while changing the schedule and the amount of storage occupied by each intermediate result.

### FIPS 205 – SLH-DSA (SPHINCS+)

The Stateless Hash Based Digital Signature Algorithm (SLH-DSA) authenticates a message through a hierarchy of hash trees. A verifier uses information in the signature to recompute the root associated with the public key. The signer need not maintain a persistent counter identifying the next unused signing leaf [12]. A small public key can consequently coexist with a substantial signature.

{ref:sizes} compares two categories common to both standards. A NIST category specifies a reference level of attack cost. It does not require the schemes to have the same mathematical construction, key length or implementation cost. Within SLH-DSA, the suffixes s and f indicate parameter choices favouring smaller signatures and faster signing respectively.

{table:sizes} Encoded lengths at corresponding NIST security categories [2], [12]
| Signature scheme | Category | Public key (bytes) | Signature (bytes) |
| ML-DSA-65 | 3 | 1,952 | 3,309 |
| SLH-DSA-SHAKE-192s | 3 | 48 | 16,224 |
| SLH-DSA-SHAKE-192f | 3 | 48 | 35,664 |
| ML-DSA-87 | 5 | 2,592 | 4,627 |
| SLH-DSA-SHAKE-256s | 5 | 64 | 29,792 |
| SLH-DSA-SHAKE-256f | 5 | 64 | 49,856 |

A system that stores many trusted public keys may favour the shorter keys. Where one public key authenticates many messages, the number of bytes transferred per signature may carry more weight. ML-DSA-44 belongs to category 2, for which FIPS 205 specifies no directly matching set.

### FIPS 206 – FN-DSA (Falcon), under development

NIST also selected Falcon. Its signing procedure uses a lattice trapdoor, private information that makes it possible to sample a suitable short solution efficiently. The numerical precision needed during this sampling is an important implementation consideration [14]. The proposed standard uses the name FN-DSA [15]. NIST lists FIPS 206 as under development [13]. Falcon submission measurements are consequently kept separate from the final standard parameters in {ref:sizes}.

## Motivation for accelerating ML-DSA

The motivation for the present work is to improve performance over software execution on general purpose and embedded processors. A software implementation can exploit vector instructions and reuse intermediate results. An FPGA offers a further choice. The circuit that generates a matrix polynomial can work on the next polynomial while a multiplier consumes the preceding one. This opportunity recurs in all three operations.

Memory determines how much of this overlap is practical. At the largest parameter set, a matrix contains 56 polynomials of 256 coefficients each. Storing every coefficient in 23 bits would require 329,728 bits before allocating space for the input vector, partial sums or output. Generating entries as required reduces the storage demand. It also makes the arithmetic sensitive to the rate at which the sampler supplies the next entry.

Signing exposes a further tradeoff. The public matrix remains unchanged when an attempt fails, whereas the masking polynomials must change. Retaining the matrix saves regeneration, but occupies memory during the other phases of signing. The value of retaining an entry depends on whether its regeneration would actually delay the next calculation.

## Engineering problem and research gap

### Performance of a shared datapath

The problem is to minimise the time from acceptance of a command to acceptance of its result across all nine combinations of operation and parameter set. The implementation must fit the target device and preserve the ordering of the data. In particular, one operation may reuse a memory location only after the last consumer has obtained the previous contents.

For a command lasting C clocks at an operating frequency f, the elapsed core time is C/f. If successive operations also require an average of G clocks between completion and the next accepted command, the sustained rate for a continuously supplied, serial workload is

{math} R = f / (E[C] + E[G]).

Here E denotes the workload mean. A pipeline register may improve the clock frequency while increasing C. A wider multiplier may lower C while increasing the time needed to select its operands. An improvement in the complete operation therefore depends on both the clock period after routing and the number of clocks consumed. For signing, the distribution of C also depends on how often the algorithm rejects a candidate.

### Evidence from existing architectures

Sun, Wang and Ikeda address interruptions between processing stages in PALS by reordering data for the following stage and matching the rates of adjacent units [16]. Ni et al. coordinate hashing, sampling and polynomial arithmetic in LightHD [17]. Their signer includes key generation, and they describe verification separately. The area reported for that signer cannot be assigned to a core containing all three controllers without accounting for the difference in scope.

These studies establish that scheduling affects performance. They leave a specific design decision open for the present implementation. When a single memory system serves all three operations, advancing one task can displace a read required by another. The saving from an earlier start can then disappear at the next dependency. A standalone transform time cannot determine the net effect.

The research therefore examines where overlap reduces complete operation time within a fixed set of shared resources. It also examines how to check that the new schedule preserves intermediate data, rejection behaviour and the final byte sequence. A meaningful comparison requires both a stated measurement interval and a record of which inputs and outcomes were checked. The available performance tables alone do not establish equivalent verification coverage across implementations.

## Research objectives

{ref:objectives} links each objective to an observable outcome. The project uses the reference C implementation [18] to generate expected results for controlled inputs. A software speed comparison requires separate timing evidence for the processor, compiler and algorithm version under consideration.

{table:objectives} Research objectives and evaluation criteria
| Objective | Evidence used for assessment |
| Implement the three ML-DSA operations at categories 2, 3 and 5. | Compare encoded key pairs, signatures and verification decisions for each parameter set. |
| Coordinate hashing, sampling and polynomial arithmetic. | Trace when operands become available, when memory requests succeed and when dependent work starts. |
| Reduce operation latency within the target FPGA resources. | Relate cycles per command and signing attempts to routed timing, memory blocks, logic, registers and multipliers. |
| Verify data handling and control. | Check known answers, independently prepared cases, invalid inputs and transfers interrupted by a receiver. Record the conditions exercised. |
| Assess performance against published implementations. | Compare like operations under stated platform, algorithm and measurement boundaries. Identify differences that prevent a direct speed comparison. |

## Contributions of the present work

The contribution lies in the organisation and evaluation of the accelerator. The signature algorithm, its transforms and the Keccak permutation are established constructions [2], [5]. The following design choices concern their integration.

### An integrated execution schedule

Three controllers share two Keccak engines, a sampler, a number theoretic transform (NTT) engine, polynomial processing logic and four memory banks. A single controller owns the datapath for each accepted command. Within that command, independent tasks can proceed concurrently. For example, the signing controller can start hashing the encoded high coefficients of a completed row while arithmetic continues on subsequent rows. A failed signing attempt must release outstanding work before the next attempt reuses its storage.

### Verification tied to complete operations

The verification environment combines comparison against published test cases with a Universal Verification Methodology (UVM) testbench. For selected tests, a monitor records accepted transfers and a scoreboard compares them with the expected values. This separates a wrong result from a correct word sent twice, sent out of order or assigned to the wrong command. The evaluation distinguishes checked cases, conditions observed during testing and the fraction of the verification plan completed.

## Scope and limitations

The core implements the pure ML-DSA interface for ML-DSA-44, ML-DSA-65 and ML-DSA-87. It accepts a message and context or an already formatted message for internal testing. The latter path relies on the caller to supply the correct bytes. The work excludes the separate prehash interface and direct submission of the intermediate message digest. The length counter allows 65,535 bytes including the 64 byte public key digest, the message and any formatting. This leaves 65,469 message bytes with an empty context in the ordinary interface. These are limits of the present implementation.

The host supplies the key generation seed and the signing randomness. The core does not assess their entropy.

The evaluation distinguishes the Artix-7 XC7A200T implementation reports from physical measurements on a Cyclone V DE1-SoC board. A timing report describes a particular routed design under specified constraints. A board counter records clocks at the configured frequency. Neither includes host communication unless the stated interval explicitly covers it. FPGA logic resources are reported in the native units of each family.

Functional tests provide evidence for the cases exercised. They do not constitute formal proof or certification. Resistance to power and electromagnetic analysis, deliberate fault injection and other physical attacks remains outside this study. The work makes no claim of measured energy savings or secure key storage.

## Thesis organisation

Chapter 2 develops the mathematical relations and data dependencies of ML-DSA. Chapter 3 reviews how software and hardware implementations handle those dependencies and establishes the conditions for comparing their results. Chapter 4 describes the hardware architecture, its implementation and the measured performance. Chapter 5 explains how the design was verified, presents the simulation and board results and identifies the remaining gaps in coverage.

## References

[1] B. Moran, H. Tschofenig, and H. Birkholz, “A Manifest Information Model for Firmware Updates in Internet of Things (IoT) Devices,” RFC 9124, Jan. 2022. https://doi.org/10.17487/RFC9124

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[3] National Institute of Standards and Technology, “Advanced Encryption Standard (AES),” FIPS 197, update 1, May 2023. https://doi.org/10.6028/NIST.FIPS.197-upd1

[4] M. Dworkin, “Recommendation for Block Cipher Modes of Operation: The CMAC Mode for Authentication,” NIST SP 800-38B, May 2005, updated Oct. 2016. https://doi.org/10.6028/NIST.SP.800-38B

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[6] National Institute of Standards and Technology, “Module-Lattice-Based Key-Encapsulation Mechanism Standard,” FIPS 203, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.203

[7] National Institute of Standards and Technology, “Digital Signature Standard (DSS),” FIPS 186-5, Feb. 2023. https://doi.org/10.6028/NIST.FIPS.186-5

[8] P. W. Shor, “Polynomial-Time Algorithms for Prime Factorization and Discrete Logarithms on a Quantum Computer,” SIAM J. Comput., vol. 26, no. 5, pp. 1484–1509, Oct. 1997. https://doi.org/10.1137/S0097539795293172

[9] L. K. Grover, “A fast quantum mechanical algorithm for database search,” in Proc. 28th Annu. ACM Symp. Theory Comput. (STOC), May 1996, pp. 212–219. https://doi.org/10.1145/237814.237866

[10] National Institute of Standards and Technology, “What Is Post-Quantum Cryptography?” Accessed 14 Dec. 2026. https://www.nist.gov/cybersecurity/what-post-quantum-cryptography

[11] G. Alagic et al., “Status Report on the Fourth Round of the NIST Post-Quantum Cryptography Standardization Process,” NIST IR 8545, Mar. 2025. https://doi.org/10.6028/NIST.IR.8545

[12] National Institute of Standards and Technology, “Stateless Hash-Based Digital Signature Standard,” FIPS 205, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.205

[13] National Institute of Standards and Technology, “Post-Quantum Cryptography Standardization,” accessed 14 Dec. 2026. https://csrc.nist.gov/projects/post-quantum-cryptography/post-quantum-cryptography-standardization

[14] G. Alagic et al., “Status Report on the Third Round of the NIST Post-Quantum Cryptography Standardization Process,” NIST IR 8413, July 2022, updated Sep. 2022. https://doi.org/10.6028/NIST.IR.8413-upd1

[15] R. Perlner, “FIPS 206: FN-DSA (Falcon),” presented at the Sixth NIST Post-Quantum Cryptography Standardization Conference, Sep. 2025. https://csrc.nist.gov/presentations/2025/fips-206-fn-dsa-falcon

[16] P. Sun, Q. Wang, and M. Ikeda, “PALS: A High-Speed ML-DSA Hardware Accelerator with Enhanced Pipeline on FPGA,” in Proc. IEEE Int. Conf. Integrated Circuits, Technologies and Applications (ICTA), 2025. https://doi.org/10.1109/ICTA68203.2025.11330133

[17] Z. Ni, A. Khalid, Z. Zhang, Y. Cui, W. Liu, and M. O’Neill, “LightHD: A Lightweight and High-Performance Hardware Accelerator of CRYSTALS-Dilithium,” IEEE Trans. Comput., vol. 75, no. 5, pp. 2007–2019, May 2026. https://doi.org/10.1109/TC.2026.3666457

[18] CRYSTALS team, CRYSTALS-Dilithium, reference and AVX2 implementations. Local reference directory, Git tree 91865ef1cd9d166effdbad6f0ba5f398e1b5103c. Upstream repository accessed 14 Dec. 2026. https://github.com/pq-crystals/dilithium
