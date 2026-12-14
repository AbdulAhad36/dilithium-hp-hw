# Introduction and Motivation

A manufacturer publishes a software update. Before a device downloads it, someone replaces the file with another of exactly the same size and gives it the same name. The download finishes without a single error, yet running the file could give someone else control of the device. What information would allow the device to tell the two files apart?

The manufacturer could send a second copy for comparison. That would double the amount of data sent and still leave a problem. If someone could replace the first copy, what would prevent that person from replacing the second one as well?

A practical solution has to give the device two pieces of information. It needs a way to recognise the exact file the manufacturer approved and a way to check that the approval is genuine. A digital signature serves both purposes. This thesis examines how a digital circuit can create and check such signatures, and how quickly it can do so compared with a processor running software.

## What a device needs to check

The software that controls a device is often called its firmware. Suppose the manufacturer has approved version 12 of the firmware. It can calculate a short number from the contents of the file and send that number with the update. The device can carry out the same calculation on its copy. If the numbers differ, the device knows that the files differ.

A calculation designed for this purpose is called a cryptographic hash function. The number it produces is called a digest, or simply a hash. The function always gives the same result for the same input. A useful property for this application is that, given one file, it should be extremely difficult to find a different file that gives the same result.

For an update, the manufacturer can place the digest in a small file together with the intended device model and release information. This description of the update is called a manifest [1]. Anyone who changes the firmware can calculate a new digest. To protect the description itself, the manufacturer signs the manifest.

Signing is a calculation that takes the contents of a message and a secret number or collection of numbers, called a private key. Here the message is the manifest. The calculation produces a separate sequence of bytes called the digital signature. Copying the signature to a different manifest should cause the check to fail because the calculation depends on the contents of the original message.

The device carries a second, related value called the public key. The manufacturer can install it at the factory. The device uses this key, the manifest and the signature to obtain a yes or no answer. This operation is called verification [2]. If the signature passes, the device can trust the digest in the manifest and compare it with the digest of the downloaded firmware.

An older release illustrates the limit of these checks. Suppose the device already runs version 12 and someone sends version 11 with its genuine signature and the correct file. Both checks would pass. A device that remembers the last accepted manifest sequence number can still refuse one with an earlier number.

These are three separate requirements. Integrity means that the contents have stayed intact. Authentication establishes that the approval came from a trusted source. Freshness prevents an old approval from being mistaken for a new one. A fourth requirement, confidentiality, means keeping the contents private. A manufacturer may allow anyone to read the firmware while reserving the right to approve a release.

## How different methods protect information

An engineer choosing how to protect data needs to know who can read it, who can change it and who has to check it. Consider a private command sent to one machine and a public update intended for every machine of the same model. The two situations call for different arrangements.

### FIPS 197 - AES (Advanced Encryption Standard)

A controller sending a private command can first convert it into a form that someone listening to the connection cannot understand. This conversion is encryption. The receiving machine reverses it to recover the command. If both ends use the same secret key, the method is called symmetric encryption.

The Advanced Encryption Standard (AES) specifies one way to perform this calculation. It operates on 128 bits, or 16 bytes, at a time. The key may contain 128, 192 or 256 bits [3]. These rules are published as Federal Information Processing Standard (FIPS) 197. A standard specifies the calculation closely enough for equipment made by different manufacturers to exchange data.

Keeping the command private solves only part of the problem. The receiver also needs to detect changes. A way of using AES called Galois/Counter Mode adds a short check value, called a tag, to the encrypted command. The tag can also cover information that needs to remain readable, such as the address of the receiving machine [4].

### What a hash can tell the receiver

A small example shows how a hash responds to a change in the input. Applying the hash function SHA3-256 [5] to the text “Version 12” produces a result beginning with 8ce2ec0f. Changing only the last character to give “Version 13” produces a result beginning with 4a702535. Both inputs contain exactly ten characters, including the space, with no quotation marks or line ending.

The letters a to f and the digits 0 to 9 are a compact way to display binary data. Each pair represents one byte. Only the first four bytes are shown here to make the difference easy to see. A device using this function would compare all 32 bytes. The result occupies the same space whether the input is a short line of text or a complete firmware file.

### Who can create a valid check value

The hash in the example is easy for anyone to calculate. Two machines that already share a secret can include it in a different kind of calculation, called a message authentication code (MAC). One machine produces a tag and the other checks it using the same secret [6]. Both machines can produce a valid tag.

If the machines have never communicated, they need a way to agree on a secret first. A key encapsulation mechanism (KEM) gives them a way to do that even when someone can observe the connection [7]. Once they have the secret, they can use it to protect subsequent messages.

{ref:mechanisms} shows how the choice changes with the task. For a public release, the important question is whether the ability to check a message also gives the receiver the power to approve a new one.

{table:mechanisms} Choosing a method to protect a message
| Task | Method | What the receiver can do |
| Keep a command private | Encrypt with a shared key | Recover the command with the same key |
| Protect a private command against changes | Use AES with Galois/Counter Mode | Read the command and check the tag |
| Check a downloaded file | Compare its hash with a trusted value | Detect a change to the contents |
| Check a message between two trusted machines | Use a message authentication code | Check a tag and create new tags using the shared secret |
| Set up a private connection | Use key encapsulation | Obtain the same secret as the sender |
| Check a public release | Verify a digital signature | Check the approval while the manufacturer retains the signing key |

## Why a public key is useful

Suppose a manufacturer gave every device the same secret for checking updates. Taking that secret from one device would allow someone to create a valid tag for a modified update and send it to all the others. Giving each device a different secret would limit the damage, but the manufacturer would then have to prepare a different tag for each device.

With a digital signature, the manufacturer signs the release once. Every device can hold the same public key. Someone who reads that key from a device learns exactly what the manufacturer intended to distribute. The protection depends on how difficult it is to use this public information to produce a signature for a new message.

### FIPS 186-5 - DSS (Digital Signature Standard)

The Digital Signature Standard describes several ways to create this relationship between two keys. They include RSA and two methods that use points on mathematical curves, ECDSA and EdDSA. The older Digital Signature Algorithm (DSA) remains available for checking existing signatures [8]. These names identify different calculations for carrying out the same basic task.

The public key must reach the device through a source it trusts. Otherwise, someone could supply a new public key along with a modified file and a matching signature. One solution is for an authority the device already trusts to sign a document linking the manufacturer to its public key. This document is a digital certificate [9].

The mathematics behind the keys explains why the choice of calculation matters. Multiplying two prime numbers is easy. For example, 17 × 23 gives 391. Starting with 391 and finding the two primes takes a little more work. Finding those factors for a suitably chosen number hundreds of digits long is a much harder problem. Anyone who could efficiently find the two secret prime factors of an ordinary RSA public key could recover the signing key.

The methods based on curves use a different calculation. Starting with a known point, a private number determines how many times to combine that point with itself. The resulting point is public. Finding the private number from the points is called the discrete logarithm problem. A related calculation also allows two parties to agree on a secret using a method called Diffie–Hellman [10].

## Why quantum computing changes the choice

A device may keep the same public key for years. Throughout that time, anyone can study the key. If a faster way of reversing the calculation becomes available, equipment already in service can become vulnerable without any change to its software.

This possibility became a concern when Shor showed that a sufficiently powerful quantum computer could efficiently find prime factors and solve discrete logarithm problems [11]. A quantum computer uses physical properties of quantum systems to carry out certain calculations in ways that conventional computers cannot. In the update example, recovering the private key would let someone approve a modified file. The device could perform every check correctly and still accept the forgery.

The risk can begin even earlier for a private conversation. Someone can record encrypted traffic today and keep it until a way to recover the secret becomes available. A system designer therefore has to consider how long the information must remain private as well as how long the equipment will remain in service [12].

The advantage of a quantum computer depends on the problem. Suppose there are a million possible keys, one correct answer and no useful pattern to guide a search. A conventional search may need hundreds of thousands of trials. In an ideal quantum search, Grover’s algorithm needs on the order of a thousand checks, the square root of a million [13]. This example counts checks. The time required to carry out each check also matters.

## How the standards evolved

Replacing a signature scheme affects both ends of a connection. A new signing program is of little use if the device receiving the update cannot read the signature. Manufacturers therefore need common rules for generating keys, arranging the bytes of a signature and deciding which inputs to accept.

In December 2016, the US National Institute of Standards and Technology (NIST) invited proposals for algorithms designed to withstand attacks using conventional and quantum computers. These methods are known as post quantum cryptography. The computers running them can be ordinary processors. NIST announced its first selections in July 2022, issued drafts in August 2023 and published the first three final standards on 13 August 2024 [14].

### FIPS 202 - SHA-3 and SHAKE (Keccak)

The earlier hash example gave a result of 32 bytes. Dilithium also needs to do something that may at first seem like the opposite. It stores a small starting value and uses it to generate a long sequence of numbers. The starting value is called a seed. Given the same seed and the same instructions, two machines can generate exactly the same sequence.

Both tasks use a calculation called Keccak. FIPS 202 specifies how to use it for the SHA-3 family of hash functions and for two functions called SHAKE128 and SHAKE256 [5]. With SHA3-256 the answer always has 32 bytes. With SHAKE the caller decides how many bytes to read. This gives Dilithium a way to send a seed in place of a large table of numbers that the receiver can recreate.

### FIPS 203 - ML-KEM (CRYSTALS-Kyber)

Consider a sensor that needs to send private readings to a server. The sensor has a trusted copy of the server’s public key. The server keeps the matching private key. The two need a common secret before they can protect the readings with a method such as AES.

ML-KEM, the standard based on Kyber, lets the sensor calculate two values using the public key and fresh random numbers [7]. One is the secret the sensor keeps. The other is a block of data it sends to the server, called the ciphertext. The server uses its private key to recover the same secret from that block. An observer can see the block travelling over the connection.

What makes recovering the secret difficult for an observer is that the public calculations include small, deliberately introduced changes to the numbers. Someone trying to solve the equations has to account for those unknown changes as well. A similar idea appears in the construction of a Dilithium public key.

The three options, ML-KEM-512, ML-KEM-768 and ML-KEM-1024, all give the two parties a secret of 32 bytes. They differ in the amount of data the sensor must store and send and in the level of protection they are designed to provide.

### FIPS 204 - ML-DSA (CRYSTALS-Dilithium)

For the firmware release, the manufacturer may have no direct connection to the device at all. It needs to send an approval that the device can check on its own. FIPS 204 describes how to do this using the signature scheme derived from Dilithium [2]. Its full name is the Module-Lattice-Based Digital Signature Algorithm (ML-DSA). The name refers to the mathematical structure used to build the keys.

The signer prepares a temporary set of numbers, combines information from them with the message and calculates a response using the private key. Some responses could give away information about that key. The signer checks the result before releasing it. When a check fails, it tries again with new values. Only the successful result reaches the device.

This matters for the design of a fast signing circuit. Even two messages of the same length can take different amounts of time to sign. The circuit must also handle three sizes of calculation, called ML-DSA-44, ML-DSA-65 and ML-DSA-87. Chapter 2 follows one signature through these calculations.

### FIPS 205 - SLH-DSA (SPHINCS+)

Another way to build a signature is to use a hash repeatedly. Imagine four values arranged in a row. Hashing the first pair together produces one value, and hashing the second pair produces another. Hashing these two results together leaves a single value. Drawing a line from each input to its result gives a tree. The last value is called the root.

The scheme based on SPHINCS+ uses several such trees. The signature gives the receiver the information needed to work up to a root that it can compare with the public key. The signer can create another signature without keeping a record of every tree position already used. This is the meaning of the word stateless in the name of the standard [15].

The amount of information carried in the signature can be substantial. Two options at the same security level use a public key of just 32 bytes. One produces signatures of 7,856 bytes. The option designed for faster signing produces signatures of 17,088 bytes. A device that receives many messages pays this communication cost with every signature.

### FIPS 206 - FN-DSA (Falcon)

Small signatures are particularly useful when a device has limited space to store messages. Falcon aims to keep signatures compact. NIST selected it for standardisation and lists the corresponding standard, FN-DSA, as forthcoming [16].

A sheet of graph paper provides a simple picture of the mathematics. The intersections form a regular pattern of points called a lattice. A location marked between the lines has several grid points nearby. Falcon works with a much more complicated pattern in many dimensions. A hash of the message determines a target, and the private key helps the signer choose a suitable nearby point [17].

The way the signer chooses among nearby points matters. Some must be more likely than others. Producing those probabilities accurately requires care in the arithmetic used by the signing circuit [18]. This illustrates how a choice that saves space in a transmitted signature can affect the work inside a device.

{ref:standards} distinguishes the functions used within a signature scheme from the methods that establish a secret or produce a complete signature.

{table:standards} Standards and their roles in a cryptographic system
| Publication | Original design | Purpose | Status on 13 December 2026 |
| FIPS 202 | Keccak | Hash a message or generate a sequence of bytes | Published August 2015 |
| FIPS 203 | CRYSTALS-Kyber | Establish a shared secret | Published August 2024 |
| FIPS 204 | CRYSTALS-Dilithium | Create and verify a digital signature | Published August 2024 |
| FIPS 205 | SPHINCS+ | Sign and verify using trees of hashes | Published August 2024 |
| FIPS 206 | Falcon | Produce compact signatures | In development |

## Research motivation and scope

A device that checks a signature before starting a program has to wait for the answer. The time spent on one check is called latency. A service receiving many signing requests has another concern. How many requests can it finish in a second? This rate is called throughput.

Dilithium repeats the same arithmetic on many groups of numbers. Software can process several numbers with a single instruction, but a processor still needs time to fetch them and put them in the right order. A field programmable gate array (FPGA) is a chip whose internal connections can be configured to build circuits for particular tasks. One circuit can prepare the next group of numbers while another multiplies the current group.

Whether this saves time depends on how the two circuits work together. If they need the same memory connection at the same instant, one has to wait. Two published designs illustrate this issue. The authors of PALS [19] examined the time spent rearranging data between calculations. LightHD [20] shows how the generation of new values can proceed alongside arithmetic.

The main objective of this thesis is to improve the speed of Dilithium by designing an FPGA accelerator, a circuit dedicated to performing these calculations. Its performance is assessed against software on general purpose and embedded processors. The study covers the creation of keys, signing and verification at all three security levels. It also examines how much of the FPGA each part of the design requires.

The time to sign a message includes the work discarded on unsuccessful attempts. The time to verify a signature depends in part on why a check fails. A file with a missing field may be rejected immediately. A change to one character may only be discovered at the final calculation. These differences matter when selecting cases for a performance comparison.

The project checks the circuit against published examples with known answers. A separate simulation environment also supplies inputs, watches the circuit’s outputs and checks how it behaves when data is delayed. This environment follows the Universal Verification Methodology (UVM), a common way of organising tests for digital circuits. Chapter 2 explains the calculations being tested. Chapter 3 examines published implementations, and Chapter 4 presents the design and its verification results.

## References

[1] B. Moran, H. Tschofenig, and H. Birkholz, “A Manifest Information Model for Firmware Updates in Internet of Things (IoT) Devices,” RFC 9124, Jan. 2022. https://doi.org/10.17487/RFC9124

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[3] National Institute of Standards and Technology, “Advanced Encryption Standard (AES),” FIPS 197, update 1, May 2023. https://doi.org/10.6028/NIST.FIPS.197-upd1

[4] M. Dworkin, “Recommendation for Block Cipher Modes of Operation: Galois/Counter Mode (GCM) and GMAC,” NIST SP 800-38D, Nov. 2007. https://doi.org/10.6028/NIST.SP.800-38D

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[6] M. Dworkin, “Recommendation for Block Cipher Modes of Operation: The CMAC Mode for Authentication,” NIST SP 800-38B, May 2005, updated Oct. 2016. https://doi.org/10.6028/NIST.SP.800-38B

[7] National Institute of Standards and Technology, “Module-Lattice-Based Key-Encapsulation Mechanism Standard,” FIPS 203, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.203

[8] National Institute of Standards and Technology, “Digital Signature Standard (DSS),” FIPS 186-5, Feb. 2023. https://doi.org/10.6028/NIST.FIPS.186-5

[9] D. Cooper et al., “Internet X.509 Public Key Infrastructure Certificate and Certificate Revocation List (CRL) Profile,” RFC 5280, May 2008. https://doi.org/10.17487/RFC5280

[10] E. Barker, L. Chen, A. Roginsky, A. Vassilev, and R. Davis, “Recommendation for Pair-Wise Key-Establishment Schemes Using Discrete Logarithm Cryptography,” NIST SP 800-56A Rev. 3, Apr. 2018. https://doi.org/10.6028/NIST.SP.800-56Ar3

[11] P. W. Shor, “Polynomial-Time Algorithms for Prime Factorization and Discrete Logarithms on a Quantum Computer,” SIAM J. Comput., vol. 26, no. 5, pp. 1484–1509, Oct. 1997. https://doi.org/10.1137/S0097539795293172

[12] L. Chen et al., “Report on Post-Quantum Cryptography,” NIST IR 8105, Apr. 2016. https://doi.org/10.6028/NIST.IR.8105

[13] L. K. Grover, “A fast quantum mechanical algorithm for database search,” in Proc. 28th Annu. ACM Symp. Theory Comput. (STOC), May 1996, pp. 212–219. https://doi.org/10.1145/237814.237866

[14] G. Alagic et al., “Status Report on the Fourth Round of the NIST Post-Quantum Cryptography Standardization Process,” NIST IR 8545, Mar. 2025. https://doi.org/10.6028/NIST.IR.8545

[15] National Institute of Standards and Technology, “Stateless Hash-Based Digital Signature Standard,” FIPS 205, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.205

[16] National Institute of Standards and Technology, “Post-Quantum Cryptography Standardization: Selected Algorithms,” accessed Dec. 13, 2026. https://csrc.nist.gov/projects/post-quantum-cryptography/post-quantum-cryptography-standardization/selected-algorithms

[17] G. Alagic et al., “Status Report on the Third Round of the NIST Post-Quantum Cryptography Standardization Process,” NIST IR 8413, July 2022, updated Sep. 2022. https://doi.org/10.6028/NIST.IR.8413-upd1

[18] R. Perlner, “FIPS 206: FN-DSA (Falcon),” presented at the Sixth NIST Post-Quantum Cryptography Standardization Conference, Sep. 2025. https://csrc.nist.gov/presentations/2025/fips-206-fn-dsa-falcon

[19] P. Sun, Q. Wang, and M. Ikeda, “PALS: A High-Speed ML-DSA Hardware Accelerator with Enhanced Pipeline on FPGA,” in Proc. IEEE Int. Conf. Integrated Circuits, Technologies and Applications (ICTA), 2025. https://doi.org/10.1109/ICTA68203.2025.11330133

[20] Z. Ni, A. Khalid, Z. Zhang, Y. Cui, W. Liu, and M. O’Neill, “LightHD: A Lightweight and High-Performance Hardware Accelerator of CRYSTALS-Dilithium,” IEEE Trans. Comput., vol. 75, no. 5, pp. 2007–2019, May 2026. https://doi.org/10.1109/TC.2026.3666457
