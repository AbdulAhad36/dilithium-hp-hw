# Dilithium and the ML-DSA Standard

Two devices receive what appears to be the same software release. The first receives the original description of the update, which says “Version 12”. The second receives a copy in which someone has changed the last digit to 3. Both receive exactly the same digital signature. How can one device accept the signature and the other reject it?

A signature is a separate piece of data that accompanies a message. In this example, the message is the description of the update. The device already has a public key that it trusts. It supplies the message, the signature and that public key to a calculation that returns one of two answers, accept or reject.

Dilithium is a set of rules for creating the keys, producing the signature and carrying out that final check. The central idea is that the manufacturer and the device can arrive at the same number by different calculations. One calculation requires a secret that only the manufacturer holds. The other uses information that anyone can read. Understanding how the two calculations agree is the starting point for understanding Dilithium.

## From CRYSTALS-Dilithium to FIPS 204

Ducas and colleagues described CRYSTALS-Dilithium in a paper published in 2018 [1]. The design went through several revisions before the National Institute of Standards and Technology (NIST) used version 3.1 as the basis for FIPS 204 [2], [3]. The standard calls the resulting scheme the Module-Lattice-Based Digital Signature Algorithm (ML-DSA). The hardware in this thesis follows that standard.

A common set of rules matters because the manufacturer and the device may use different programs or circuits. They have to agree on what each byte means. Even if the two sides perform the same arithmetic, reading one extra byte as part of the message can change the result.

### What each side needs

Before the first release, the manufacturer generates two related keys. A key is a collection of numbers used in a calculation. The manufacturer keeps the private key in its signing system. It gives each device the corresponding public key through a trusted process, for example during production. The manufacturer can then approve several releases with the same pair of keys.

The manufacturer can sign the release while every device is offline. Once the manufacturer has finished, it can distribute identical copies of the message and signature to every device.

The manufacturer starts by choosing a temporary set of numbers. It calculates a value from them and combines that value with information about the message. A hash function turns this combination into a short sequence of bytes. This sequence, called the digest, determines a calculation the manufacturer must answer using its private key.

The numbers derived from the digest form the challenge. The signer’s answer is called the response. Both can be thought of as groups of numbers. The signature contains the digest, the response and a small list of corrections called a hint. The device can work out the challenge from the digest and check the response for itself. The reason for the corrections becomes clear when the public key is examined.

### Which bytes belong to the message

The manufacturer might use one signing system for both firmware and configuration files. To distinguish the two uses, it can include a label such as “firmware” when signing. This label is called the context. A device trying to verify the same file under a different label should reject the signature.

For the ordinary form of ML-DSA, the input begins with a zero byte. The next byte gives the length of the label, followed by the label and the message. For “firmware” the length is eight. Even when the label is empty, the two initial bytes are still present. A single length byte allows up to 255 bytes of context [4].

The circuit can accept the label and message separately and put them in this order, or it can receive the bytes already arranged. In both cases it processes the message itself. FIPS 204 also describes a separate method called HashML-DSA that starts by hashing the message in a prescribed way. That method is outside the scope of the circuit.

## How a device can check an answer without the secret

### A calculation small enough to follow by hand

The following example uses ordinary numbers to show how a secret can disappear from the device’s calculation. The numbers are deliberately small and the example provides no security. In particular, anyone could recover the secret by division. Its purpose is to explain one step that is harder to see in the full equations.

Suppose the manufacturer keeps the number 3 secret. Both sides know the number 5. The manufacturer multiplies 5 by 3 and publishes the result, 15. The device now knows 5 and 15.

To start signing, the manufacturer chooses 4 as a temporary number and multiplies it by 5 to obtain 20. It needs the device to recover 20 later. Sending 4 would disclose the temporary number, so the manufacturer uses it to form the response instead.

Suppose the message and the value 20 together lead to a challenge of 2. The choice of 2 is illustrative. In Dilithium the hash determines the challenge. The manufacturer multiplies the challenge by its secret, then adds the temporary number. The response is 2 × 3 + 4 = 10.

The device receives the response 10 and enough information to recover the challenge 2. It can now perform the calculation in {ref:example} using only the public numbers and the information that accompanied the message.

{table:example} Recovering the original value in a simplified example
| Step performed by the device | Calculation | Result |
| Multiply the response by the public multiplier | 5 × 10 | 50 |
| Multiply the challenge by the published result | 2 × 15 | 30 |
| Subtract the second result from the first | 50 − 30 | 20 |

The device has recovered the same 20 that the manufacturer calculated at the start. The first product contains two contributions. One is 5 × 4, which gives 20. The other is 5 × 2 × 3, which gives 30. The device can remove the second contribution because it already has 5 × 3 in the form of the public number 15.

There is still a check to perform. The device must combine the recovered 20 with the message it received and see whether that calculation leads back to the same challenge. A different message changes the input to this last step. In the full scheme the device compares the entire digest, and several other conditions must also hold.

### What changes in the real calculation

Publishing 15 and 5 in the example gives the secret away. Dilithium works with lists of numbers arranged in rows and columns. The manufacturer also adds small secret values to the products and leaves some of the less significant information out of the public key. These changes affect both the security of the calculation and the work required to check it.

The basic object is a polynomial. For example, the expression 3 + 2X + 5X² can be stored as the list 3, 2, 5. These numbers are its coefficients. The position in the list tells the computer which power of X each number belongs to. A Dilithium polynomial has 256 coefficient positions. A list of polynomials is called a vector, and a rectangular table of polynomials is called a matrix.

The public multiplier 5 in the example becomes a matrix called A. The secret 3 becomes a vector called s₁. A second secret vector, s₂, supplies the small adjustments. The result that will be used to form the public key is called t. The entire calculation can now be written in one line.

{math} t = A s_{1} + s_{2}

At the smallest security level, A has four rows and four columns. To obtain the first entry of t, the manufacturer takes the four polynomials in the first row. It multiplies each one by the matching polynomial in s₁, adds the four products and then adds the first polynomial in s₂. Each remaining row produces one more entry of t.

### Why the security level changes the amount of work

The standard provides three sets of sizes and limits. Each set is designed for a different level of resistance to attack. The two digits in the name tell the engineer how many rows and columns the public matrix has. ML-DSA-44 has four of each, giving 16 polynomials. ML-DSA-87 has eight rows and seven columns, giving 56.

The amount of data also changes. For instance, a device checking an ML-DSA-44 signature needs to receive 2,420 bytes of signature data in addition to the message. The corresponding figure for ML-DSA-87 is 4,627 bytes. {ref:parameters} separates the information a device needs from the larger private key kept by the signing system.

{table:parameters} Size of the calculation, keys and signature at each security level [2]
| Quantity | ML-DSA-44 | ML-DSA-65 | ML-DSA-87 |
| Security level | 2 | 3 | 5 |
| Rows × columns of A | 4 × 4 | 6 × 5 | 8 × 7 |
| Polynomials in A | 16 | 30 | 56 |
| Public key (bytes) | 1,312 | 1,952 | 2,592 |
| Private key in its expanded form (bytes) | 2,560 | 4,032 | 4,896 |
| Signature (bytes) | 2,420 | 3,309 | 4,627 |
| Digest inside the signature (bytes) | 32 | 48 | 64 |

### What makes a forgery difficult

Returning to the small example, division worked because the published number was an exact multiple of the secret. In the real calculation the added values in s₂ are unknown. At Level 2, each coefficient in either secret vector can be −2, −1, 0, 1 or 2. Each adjustment is small, but a possible solution must account for all the adjustments across the equations at once.

One way to picture the problem is to imagine points arranged in a regular pattern, called a lattice. The observer sees a position that has been shifted a little and has to work out which point it came from. This picture is easy to draw on paper. The actual problem involves many dimensions. The problem of working backwards from these disturbed equations is related to Module Learning With Errors. The word error here describes a value added on purpose. It has nothing to do with a fault in the circuit.

An attacker could also try to produce just one accepted signature without recovering the private key. That requires finding a response small enough to pass the size checks and consistent with a challenge calculated from the message and the response itself. Changing the response to satisfy one condition may change the challenge that the attacker has to answer.

The security analysis studies problems of this kind under the names Module Short Integer Solution and SelfTargetMSIS. The first concerns finding a combination of small numbers that satisfies a public equation. The second also captures the requirement that the answer must agree with a value obtained by hashing. Jackson, Miller and Wang examined the latter problem under assumptions that allow an attacker to use quantum computations [5].

The quantum methods discussed in Chapter 1 for finding prime factors and discrete logarithms do not directly solve these problems. Confidence in Dilithium rests on the difficulty of the new problems and the assumptions behind the security analysis. There is also a separate engineering concern. A circuit could give the right answers and still reveal something about the secret through changes in power consumption. A test of the answers alone cannot measure that risk.

## How the circuit prepares and processes the numbers

### Recreating a large matrix from a small seed

A device checking a Level 5 signature needs 56 polynomials, each with 256 entries. Sending all 14,336 entries with the public key would take considerable space. Instead, the manufacturer includes a short starting value, the seed, in the public key. Both parties use the same procedure to generate the matrix from it.

The seed alone would give the same sequence every time. To get a different sequence for each position, the calculation also takes the column and row numbers. A device can therefore generate the entry it needs directly, even if it has no space to keep the whole matrix.

The function that supplies these bytes is SHAKE128. Inside it, a calculation called Keccak repeatedly mixes a group of 1,600 bits. After taking in the seed and the position numbers, the function returns a block of bytes. If the caller needs more bytes, Keccak mixes the bits again and the next block becomes available [6].

A related function, SHAKE256, supplies bytes for the secret vectors and temporary signing values. It also calculates the digest of the public key and the digest used in the signature. What happens to the bytes depends on the task. A digest can be used as it stands. To obtain a polynomial, another calculation has to select numbers from those bytes.

### Selecting numbers without favouring some values

Suppose a circuit produces numbers from 0 to 15 with equal probability, but the application needs digits from 0 to 9. Taking the last decimal digit would give 0 two chances to appear, from 0 and 10. The digit 9 would have just one chance. Discarding values from 10 to 15 and drawing again gives each accepted digit the same chance.

Selecting numbers according to a rule like this is called sampling. For the public matrix, the sampler reads 23 bits at a time from a group of three bytes. Those bits can represent numbers up to 8,388,607. The largest value permitted for a matrix entry in this representation is 8,380,416. The sampler ignores larger candidates and continues until it has accepted 256 values [2].

The secret coefficients need a much smaller range. At Levels 2 and 5 they lie between −2 and 2, and at Level 3 they lie between −4 and 4. The challenge follows a different rule again. Most of its 256 positions are zero. The sampler places +1 or −1 at exactly 39, 49 or 60 different positions, depending on the level. The digest determines the positions and signs. Both parties can therefore reproduce the same challenge.

### Keeping the arithmetic within fixed limits

A circuit has a fixed number of bits in which to store each result. The rules of Dilithium allow it to keep only the remainder after dividing by 8,380,417. This number is called the modulus and is usually written as q. For example, adding 3 to q and keeping the remainder gives 3. This is similar to a clock returning to 1 after passing 12.

Multiplying polynomials can also create more than 256 positions. Dilithium brings a term that reaches the end of the list back to the beginning and reverses its sign. For example, multiplying X²⁵⁵ by X gives X²⁵⁶, which counts as −1 in this arithmetic. The following notation combines the rule for the numbers with the rule for their positions.

{math} R_{q} = ℤ_{q}[X] / (X^{256} + 1)

### Making multiplication faster

Take the product (2 + 3X)(4 + 5X). The coefficient of X comes from two different pairs, 2 × 5 and 3 × 4. Together they give 22. For two polynomials with 256 positions each, many more pairs contribute to every result. Repeating this calculation for a full matrix takes a substantial amount of work.

There is an alternative way to represent a polynomial. For the same small example, setting X to 1 gives 5 for the first polynomial and 9 for the second. The product at that point is simply 5 × 9 = 45. Repeating the procedure at enough carefully selected points gives enough information to recover all the coefficients of the product.

The number theoretic transform (NTT) performs this change of representation efficiently with integer arithmetic. Once the two lists of values are ready, each entry in the first list multiplies just the corresponding entry in the second. The inverse NTT converts the result back into coefficients. The small example illustrates evaluation at a point. The actual transform uses points chosen to respect the two arithmetic rules above.

The saving grows when the same input is used many times. Every row of A needs the same vector s₁. The circuit can transform s₁ once and use the result for every row. The sampler supplies A in the required form [2].

The transform proceeds in stages. A small calculation called a butterfly combines two entries using a fixed multiplier, an addition and a subtraction. The pairs change from stage to stage. To run several butterflies at once, the circuit must be able to read several pairs from memory at the same time.

### Why the signature needs a hint

Rounding 44 to the nearest ten gives 40. Rounding 46 gives 50. Although the original numbers differ by only two, the rounded answers differ by ten. A small change near a boundary can therefore affect a calculation that uses only rounded values.

Dilithium separates a number into a rounded part and a remainder. The rounded part is often called the high part, and the remainder the low part. To save space, the public key contains only the high part of t. When the device uses it, the result can fall just across a rounding boundary from the result obtained by the signer.

The hint marks the few positions where the device needs to adjust its rounded answer. It saves the signer from having to send a separate correction for every coefficient. The example with 44 and 46 shows the effect of a boundary. Dilithium uses its own intervals and rules for rounding.

## How the manufacturer signs and the device verifies

{ref:operations} shows the three operations together. Key generation takes place before there is a message to sign. Signing happens when a release is ready. Verification can take place much later, on a device that has never communicated directly with the signing system.

{figure:operations} Creating and checking a signature under FIPS 204, Algorithms 6 to 8 [2]

### Key generation

A new key pair starts with 32 random bytes. The manufacturer combines them with the number of rows and columns in A and uses SHAKE256 to produce three starting values. The first is the public seed that allows anyone to generate A. The second allows the manufacturer to generate the two secret vectors. The third stays private and helps produce the temporary numbers needed for signing.

The manufacturer calculates t by multiplying A by s₁ and adding s₂. It splits each coefficient into a high part and a remainder. In this particular split, each unit of the high part represents 8,192 units of the original value. For example, a coefficient of 16,387 has a high part of 2 and a remainder of 3 because 2 × 8,192 + 3 = 16,387.

The standard uses t₁ for the high part and t₀ for the remainder. The same relationship applies to every coefficient in the vector.

{math} t = 8192 t_{1} + t_{0}

The public key contains the seed for A and the high part t₁. The private key carries the two secret vectors, the remainder t₀, the public seed and the secret starting value reserved for signing. It also holds a 64 byte hash of the public key. Keeping this hash saves the signer from having to calculate it again for every release. The device can calculate it directly from its copy of the public key.

### Signing

For version 12, the manufacturer takes the saved hash of the public key and appends the prepared message. Hashing them together gives a short value that depends on both the key and this particular release. The symbol μ represents that value.

The manufacturer next prepares the temporary numbers that will hide the secret part of the response. They serve the same purpose as the temporary 4 in the small example, and together they are called a mask. To generate them, the signer combines the private starting value reserved for signing, 32 bytes of fresh randomness and μ. For a repeatable result, the standard also permits the signer to set these 32 bytes to zero. This is called deterministic signing.

The first attempt uses a mask called y. The signer multiplies the matrix A by y to obtain w. It rounds this product to obtain w₁. This is the value that the device must recover later, just as it recovered 20 in the example.

The signer hashes μ followed by the bytes representing w₁. The sampler uses this digest to generate the challenge c. The signer then multiplies c by the secret vector s₁ and adds the mask. The result, called z, is the response.

{math} z = y + c s_{1}

Why would the manufacturer discard a response after doing all this work? Suppose a mask could take any integer from −5 to 5. Adding a secret contribution of +1 could give a response as large as 6. Adding −1 could give at most 4. Anyone who saw a 6 would immediately know which contribution had been used.

In this example, both choices can produce every number from −4 to 4. Keeping only responses in that common range removes the clue at the two ends. Dilithium uses a related check on every coefficient of the response. If even one falls outside its permitted range, the signer starts a new attempt.

Two further checks concern the small differences that arise when the device calculates its answer with the public key. These differences come from the secret adjustment s₂ and from the remainder t₀ omitted from the public key. Finally, the signer counts how many corrections the device will need. {ref:checks} summarises the four reasons for trying again.

{table:checks} Why a signing attempt may have to be repeated [2]
| What the signer checks | Reason for repeating an attempt | Purpose |
| Response | A coefficient is too close to an end of the range | Avoid revealing information about the secret |
| Effect of the second secret vector | A remainder is too close to a rounding boundary | Preserve the high part used in the hash |
| Effect of the omitted public key remainder | A correction is too large | Keep the adjustment within the range a hint can correct |
| Number of marked positions | More than 80, 55 or 75 positions need correction at Levels 2, 3 or 5 respectively | Fit the corrections into the space reserved in the signature |

After a failed check, the signer advances a counter so that the next attempt uses a different mask. It keeps the same message and key. A successful attempt returns the challenge digest, the response and the hint. The receiver has no need for the unsuccessful attempts.

This explains why a signing circuit can take different amounts of time for messages of equal length. NIST’s proposed corrections estimate an average of 4.36, 5.14 and 3.91 attempts per signature at Levels 2, 3 and 5 respectively [4]. Each estimate includes the successful attempt. Actual measurements depend on the cases used in a test.

### Verification

The device first checks whether it can read the signature correctly. For example, a list that marks the same position twice in one polynomial is invalid. The device must also check the size of the response coefficients. If these checks pass, the main task is to recover the rounded value w₁.

The device uses the public seed to recreate A and the received digest to recreate c. It then performs the same two multiplications and subtraction as in the small example. One product uses the response. The other uses the challenge and the public part of the key. The factor 8,192 restores the scale of the rounded public value.

{math} r = A z − c · 8192 t_{1}

In the small example, the two copies of 30 cancelled exactly. Here the first product contains A y and c A s₁. The second product contains the same c A s₁, so this secret contribution cancels again. Two differences remain because the manufacturer added s₂ and left t₀ out of the public key.

{math} r = w − c s_{2} + c t_{0}

The device rounds the result and applies the corrections marked in the hint. For a genuine signature, this recovers w₁. The device can now repeat the signer’s last hash calculation. It works out μ from the public key and the received message, then hashes μ followed by the recovered w₁. It accepts only if the digest agrees with the one in the signature and the earlier checks have passed.

The two devices at the start of the chapter received identical signatures and held the same public key. They therefore reconstruct the same w₁. The difference appears when each device calculates μ. One reads “Version 12” and the other reads “Version 13”. The first can reproduce the manufacturer’s digest. The altered message should give a different digest, so the second device rejects the signature.

### Reading the notation in the standard

The names in {ref:primitives} identify calculations already used in the example of a firmware release. They also appear in descriptions of software and hardware implementations. The table gives the purpose of each one so that the sequence can be followed without memorising the names.

{table:primitives} How the names in FIPS 204 relate to the signing process [2]
| Name in the standard | Calculation | Where it is needed |
| ExpandA | Recreate the matrix from its seed | All three operations |
| ExpandS | Choose small numbers for the two secret vectors | Key generation |
| Power2Round | Split t into the part to publish and the remainder to keep | Key generation |
| ExpandMask | Generate temporary numbers for a new attempt | Signing |
| Decompose and HighBits | Separate the rounded part from the remainder or return just the rounded part | Signing |
| SampleInBall | Choose the positions and signs of the challenge entries from the digest | Signing and verification |
| MakeHint and UseHint | Mark the positions that need correction and apply the corrections | Signing and verification |
| NTT and inverse NTT | Change how a polynomial is represented before and after multiplication | All three operations |

For readers following the exact limits, the infinity norm of a vector means the largest absolute value of any of its coefficients. For example, the largest absolute value among −7, 2 and 4 is 7. Testing this one maximum against a limit is equivalent to checking every coefficient against that limit.

Three numbers set the safety margins used in {ref:checks}. The first, γ₁, sets the range of the mask. The second, γ₂, sets the distance from the centre of a rounding interval to its boundary. The third, β, bounds how much multiplying the challenge by a small secret can add to a coefficient.

The signer leaves a margin of β at the edge of the allowed range. For the response z, the largest absolute coefficient must be less than γ₁ − β. For the low part of w − c s₂, the limit is γ₂ − β. The product c t₀ must stay strictly below γ₂ in absolute value at every position. The last check counts the marked positions in the hint.

## How software performs the calculations

A useful first test of a signing program is to give it the same key, message and signing randomness as another implementation. When all the inputs match, both should produce exactly the same signature. Comparing the bytes can reveal a difference as small as placing the context length in the wrong position.

The CRYSTALS team provides an implementation in the C programming language [7]. It separates tasks such as generating the matrix, multiplying polynomials and arranging the final bytes into individual routines. This makes it possible to follow the calculation one step at a time. The project uses this software to obtain expected answers for tests of the hardware.

A faster program can take advantage of a processor that performs the same calculation on several numbers with one instruction. On an x86 processor with suitable support, a set of instructions called Advanced Vector Extensions 2 (AVX2) provides this capability. The team arranged the coefficients so that the values needed together in a butterfly would be available to the same instruction.

The benefit can be seen in a measurement from the original study [1]. A clock cycle is the time between two successive ticks of the processor’s clock. On the same Intel Core i7-4770, the authors reported about 3,200 cycles for an earlier transform they adapted and about 1,500 cycles for their own transform. Both measurements cover one transform in an earlier version of Dilithium. Timing a complete signature would also include generating numbers, calculating hashes and repeating unsuccessful attempts.

A small processor built into a device may have very little working memory. One way to use less is to generate a single row of the matrix, process it and reuse the space for the next row. Keeping all the rows would take more memory but could save work on the next signing attempt. The pqm4 project measures execution cycles, program size and temporary memory use on the Arm Cortex-M4 [8], [9]. These figures help an engineer decide which version will fit a particular device and how long it will take to run.

## Why use a dedicated circuit?

Consider the first two rows of the public matrix. If the processor finishes multiplying the first row and only then starts generating the second, the time for the two tasks adds up. An FPGA can give each task its own circuit. The circuit that generates the numbers for the second row can start while the arithmetic circuit is still working on the first.

The benefit depends on when the data arrives. If the second row is ready in time, multiplication can continue immediately. If both circuits need the same connection to memory at once, one may have to wait. Making the multiplier faster has little effect during that wait.

Other delays follow directly from the mathematics. The signer needs the rounded product before it can calculate the challenge. It needs the challenge before it can calculate the response. A failed check causes this work to be repeated. These steps limit how much time can be saved by running several circuits together.

The useful comparison is therefore the time taken to produce a pair of keys, return an acceptable signature or reach a verification decision. Chapter 3 examines how published implementations organise this work and what their reported times include.

## References

[1] L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: A Lattice-Based Digital Signature Scheme,” IACR Trans. Cryptogr. Hardw. Embed. Syst., vol. 2018, no. 1, pp. 238–268, 2018. https://doi.org/10.13154/tches.v2018.i1.238-268

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[3] S. Bai et al., “CRYSTALS-Dilithium: Algorithm Specifications and Supporting Documentation,” version 3.1, Feb. 2021. https://pq-crystals.org/dilithium/data/dilithium-specification-round3-20210208.pdf

[4] National Institute of Standards and Technology, “FIPS 204 Potential Updates,” July 2026. https://csrc.nist.gov/files/pubs/fips/204/final/docs/fips-204-potential-updates.xlsx

[5] K. A. Jackson, C. A. Miller, and D. Wang, “Evaluating the Security of CRYSTALS-Dilithium in the Quantum Random Oracle Model,” in Advances in Cryptology, EUROCRYPT 2024, 2024. https://doi.org/10.1007/978-3-031-58751-1_15

[6] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[7] CRYSTALS team, “CRYSTALS-Dilithium Reference and AVX2 Implementations,” source repository, accessed Dec. 14, 2026. https://github.com/pq-crystals/dilithium

[8] M. J. Kannwischer, J. Rijneveld, P. Schwabe, and K. Stoffelen, “pqm4: Testing and Benchmarking NIST PQC on ARM Cortex-M4,” Second NIST PQC Standardization Conference, 2019. https://eprint.iacr.org/2019/844

[9] pqm4 contributors, “pqm4 Benchmark Results,” accessed Dec. 14, 2026. https://github.com/mupq/pqm4/blob/master/benchmarks.md
