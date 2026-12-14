# Theoretical Background of ML-DSA

The signer has access to short private polynomials that the verifier never receives. Both parties must nevertheless obtain the same input to a hash function. ML-DSA achieves this by arranging for the private terms to cancel in a public calculation. Rounding leaves a small discrepancy, and the signature carries enough information to correct its effect. This relation explains much of the arithmetic, storage and control required by the accelerator.

The name Dilithium refers to the design introduced by Ducas et al. [19] and subsequently revised in the CRYSTALS submission [20]. This thesis follows the final ML-DSA algorithms of FIPS 204 [2]. For example, the final standard uses a 64 byte digest of the public key. The challenge digest occupies 32, 48 or 64 bytes, and all of those bytes enter the challenge sampler. These differences from earlier versions affect both reference outputs and buffer lengths. The notation below follows the computation in Algorithms 6 to 8, taking account of the clarifications listed separately by NIST [21].

## Arithmetic of ML-DSA

### Coefficients and modular reduction

Let q = 8,380,417, the prime modulus used in ML-DSA. Two integers represent the same element of the finite field ℤq if their difference is a multiple of q. Storage normally uses the unique residue from 0 to q − 1. A test on magnitude instead uses the centred representative between −4,190,208 and 4,190,208. Thus the stored residue 8,380,416 has magnitude one. Applying an unsigned comparison directly to that residue would give a different result.

A reduced coefficient fits in 23 bits, but multiplying two such coefficients can require 46 bits. The form of q provides a useful reduction identity. Writing a product p as a low part L and a high part H gives

{math} q = 2^{23} − 2^{13} + 1,     p = L + 2^{23} H ≡ L + 8191 H   (mod q).

The congruence permits a circuit to replace the upper part by a shifted copy and a subtraction. The result can still exceed q. The required further reductions depend on the input bounds and on the range accepted by the next stage. Keeping a wider intermediate value is safe only if the following arithmetic preserves that range and the final encoding uses the prescribed representative.

### The polynomial ring and the sign of a wrapped term

Let X denote an indeterminate and n = 256. Coefficients are combined modulo q, while polynomial powers are reduced modulo Xⁿ + 1. The resulting ring and its representative polynomials are

{math} R_{q} = ℤ_{q}[X] / (X^{256} + 1),     a(X) = Σ_{i=0}^{255} a_{i} X^{i}.

The modulus has degree 256. Each representative has degree at most 255 and can be stored as 256 coefficients in increasing order of exponent. Addition acts on corresponding positions. Multiplication mixes positions because the term formed from indices i and j has exponent i + j.

Since X²⁵⁶ = −1 in this ring, a term reaching position 256 wraps to position zero with its sign reversed. This is negacyclic multiplication. For 0 ≤ h < 256 the coefficient of the product is

{math} (ab)_{h} = Σ_{i+j=h} a_{i} b_{j} − Σ_{i+j=h+256} a_{i} b_{j}   (mod q).

For example, the product of 1 + X²⁵⁵ and 1 + X contains a constant term and a term X²⁵⁶. These cancel, leaving X + X²⁵⁵. A cyclic convolution would instead add two at position zero. This short example distinguishes the two multiplication rules even when all the input coefficients are binary.

### Polynomial vectors and matrices

Throughout this chapter, a matrix A has k rows and ℓ columns. The vectors s₁ and s₂ contain ℓ and k polynomials respectively. Each entry belongs to the ring just defined. A subscript on a named vector such as s₁ identifies the vector, while square brackets select one of its polynomials. For row i,

{math} t[i] = Σ_{j=0}^{ℓ−1} A[i,j] s_{1}[j] + s_{2}[i],     0 ≤ i < k.

Every row uses the same s₁ but different entries of A. An implementation can retain s₁, generate the matrix in row order and accumulate one output polynomial at a time. The number of polynomial products is kℓ. Treating the matrix as a matrix of individual integers would understate the work by the cost of an entire polynomial multiplication at each position.

## Security assumptions and the public relation

A lattice consists of integer combinations of independent basis vectors. Its points are discrete, yet finding a particularly short vector can be difficult in high dimension. ML-DSA uses structured problems in which the entries are polynomials. A module here is a collection of polynomial vectors closed under addition and multiplication by elements of the ring. This structure allows many related integer operations to share the same polynomial arithmetic [19], [20].

### Learning a secret from noisy equations

The relation t = As₁ + s₂ resembles a system of linear equations. The small unknown vector s₂ perturbs all the observations. It has a bounded distribution and cannot be removed by merely collecting the coefficients of t. The public key further retains only a rounded part of t.

The decisional Module Learning With Errors (MLWE) problem asks whether a pair (A, t) sampled with this kind of small secret and error can be distinguished from a corresponding uniform pair. A related search problem asks for a secret consistent with the observations. Distinguishing the distributions and recovering the actual signing key are different tasks. The relation above motivates the assumption without identifying the encoded public key with an unrounded MLWE sample.

### Producing a forgery

A forger can succeed by producing an acceptable signature on a new message without ever recovering the private key. The Module Short Integer Solution (MSIS) problem concerns finding a nonzero vector u of bounded size for which a public matrix B satisfies Bu = 0 modulo q. Without the size constraint, solving a linear relation would miss the essential difficulty.

Dilithium also binds a short response to a challenge derived by hashing data related to that response. The associated SelfTargetMSIS problem captures this dependence of the target on the proposed solution. Jackson, Miller and Wang analyse this relation in a model that allows quantum queries to an idealised hash function [22]. Their reductions depend on the problem assumptions and parameter conditions in that model. They provide no direct guarantee about a particular FPGA circuit, its randomness or information observable during execution.

## Parameter sets and working storage

The digits in ML-DSA-65 indicate six rows and five columns. The same convention applies to the other sets. {ref:parameters} collects the values needed for computation and encoding. The challenge weight τ counts the nonzero coefficients of the challenge polynomial. The bound η limits the two secret vectors. Each coefficient of a challenge product with either vector has magnitude at most β = τη because it sums at most τ signed terms.

{table:parameters} ML-DSA parameters and encoded lengths from FIPS 204, Tables 1 and 2 [2]
| Quantity | ML-DSA-44 | ML-DSA-65 | ML-DSA-87 |
| NIST security category | 2 | 3 | 5 |
| Coefficients per polynomial, n | 256 | 256 | 256 |
| Modulus, q | 8,380,417 | 8,380,417 | 8,380,417 |
| Primitive root, ζ | 1,753 | 1,753 | 1,753 |
| Matrix dimensions, k × ℓ | 4 × 4 | 6 × 5 | 8 × 7 |
| Bits dropped, d | 13 | 13 | 13 |
| Secret bound, η | 2 | 4 | 2 |
| Challenge weight, τ | 39 | 49 | 60 |
| Product bound, β | 78 | 196 | 120 |
| Mask parameter, γ₁ | 131,072 | 524,288 | 524,288 |
| Decomposition parameter, γ₂ | 95,232 | 261,888 | 261,888 |
| Maximum hint weight, ω | 80 | 55 | 75 |
| Challenge collision strength, λ (bits) | 128 | 192 | 256 |
| Challenge digest (bytes) | 32 | 48 | 64 |
| Public key (bytes) | 1,312 | 1,952 | 2,592 |
| Encoded private key (bytes) | 2,560 | 4,032 | 4,896 |
| Signature (bytes) | 2,420 | 3,309 | 4,627 |

The widths of the internal operands and the lengths of transmitted objects follow different rules. A dense polynomial in 23 bit residues requires 736 bytes if packed without gaps. The expanded matrices therefore occupy 11,776, 22,080 and 41,216 bytes. The public key needs only a seed for the matrix and the high part of t. Those compact bytes save communication at the expense of regenerating matrix entries.

Even the largest set uses η = 2, whereas the intermediate set uses η = 4. The sampler must select its acceptance rule from the parameter set. Increasing a loop count alone would give the wrong secret distribution. Similarly, γ₁ sets the mask width, γ₂ determines the rounding intervals and ω limits the amount of correction information carried in a signature.

## Keccak and the SHAKE functions

### State and sponge construction

ML-DSA uses a common permutation for two different workloads. One consumes a message of variable length and returns a fixed number of bytes. The other starts from a short seed and supplies bytes until a sampler has enough coefficients. Both use the sponge construction of FIPS 202 [5].

Keccak partitions its 1,600 bit state into 25 lanes of 64 bits. A lane S[x,y] occupies position x + 5y in the linear order, with 0 ≤ x,y < 5. The first r bits form the rate, through which the construction accepts input and returns output. The remaining b − r bits, called the capacity, participate in every permutation but are never read directly as output. Here b = 1,600.

{ref:sponge} shows the dependency between blocks. Absorption starts from an all zero state. Each padded input block is combined with the rate by exclusive OR, then the permutation acts on all 25 lanes. After the last permutation the first output block is already available. Further output blocks require further permutations without additional message input.

{figure:sponge} Rate and capacity through absorption and squeezing, derived from FIPS 202 [5]

{table:rates} SHAKE rate, capacity and use in ML-DSA [2], [5]
| Function | Rate (bits) | Capacity (bits) | Bytes per block | Principal uses |
| SHAKE128 | 1,344 | 256 | 168 | Public matrix expansion |
| SHAKE256 | 1,088 | 512 | 136 | Secret and mask generation, message and challenge hashing, challenge sampling |

### Domain separation and padding

The choice of function affects the bits absorbed after the message. SHAKE appends the bit string 1111, whereas the fixed length SHA-3 functions append 01. Padding then inserts a one, the required number of zeros and a final one so that the total length is a multiple of the rate. These suffixes separate uses of the permutation even when the input bytes are identical.

For a byte aligned SHAKE input the suffix and first padding bit contribute hexadecimal 1F in the next free byte. The final bit contributes 80 in the last byte of the block. When both occupy the same byte the combined value is 9F. An input that already fills the rate requires another block. For SHAKE256, increasing the input from 135 to 136 bytes therefore adds a permutation during absorption.

### The round function

Keccak-f[1600] applies 24 rounds. Each round uses the same five transformations in a fixed order. Let ROT(U,s) denote a cyclic left rotation of a 64 bit lane U by s places. The lane indices below wrap modulo five. The expressions specify simultaneous updates within a step [5].

Theta first calculates the parity P[x] of the five lanes in column x. A lane then receives a correction formed from the adjacent columns. The rotation offsets one of those parities by one bit.

{math} P[x] = S[x,0] ⊕ S[x,1] ⊕ S[x,2] ⊕ S[x,3] ⊕ S[x,4]

{math} U[x,y] = S[x,y] ⊕ P[x−1] ⊕ ROT(P[x+1],1)

Rho rotates each corrected lane by a fixed offset s[x,y]. Pi places it at a new coordinate. Together these steps change which bits will interact in the next row operation.

{math} B[y,2x+3y] = ROT(U[x,y],s[x,y])

Chi introduces the nonlinear dependence. Every update uses the old contents of its row, so updating one lane in place must not change the inputs of its neighbours.

{math} V[x,y] = B[x,y] ⊕ ((¬B[x+1,y]) ∧ B[x+2,y])

Iota completes round j by adding the prescribed round constant RC[j] through exclusive OR to V[0,0]. All other lanes pass unchanged from V into the next state. The constants distinguish the successive rounds.

The fixed rotations and lane permutation can be wired directly, although the distance between connected registers still affects timing. Theta distributes shared parities, and Chi can operate on all rows concurrently. Splitting one round across several pipeline stages delays the next round of the same state. Independent states provide an opportunity to fill that interval, provided their input bytes and output destinations remain distinct.

## Number theoretic transform

### Evaluation in a finite field

The negacyclic product in Section 2.1 mixes many pairs of input coefficients. The number theoretic transform (NTT) changes the representation so that a product can be formed independently at each coordinate. The choice of modulus makes this possible. Since 512 divides q − 1, the field contains an element of multiplicative order 512. FIPS 204 chooses ζ = 1,753. It satisfies ζ²⁵⁶ = −1 and ζ⁵¹² = 1 modulo q [2].

Each odd power of ζ is a root of X²⁵⁶ + 1. Let br₈(j) reverse the eight bits of j. In the order produced by the standard, the evaluation points r[j] and the forward transform T are

{math} r[j] = ζ^{2 br₈(j)+1},     T(a)[j] = Σ_{i=0}^{255} a_{i} r[j]^{i}   (mod q).

For example, reversing 00000001 gives 10000000. The first two points are therefore ζ and ζ²⁵⁷ = −ζ. Treating consecutive output positions as consecutive odd powers would associate products with the wrong coordinates if one operand already arrived in standard transform order.

The inverse recovers coefficient i by weighting each evaluation by a negative power of its root. Here n⁻¹ = 8,347,681 is the multiplicative inverse of 256 modulo q.

{math} a_{i} = n^{−1} Σ_{j=0}^{255} T(a)[j] r[j]^{−i}   (mod q).

Substituting the forward sum leaves a sum of powers of the roots for each coefficient index h. Up to a reordering, these powers form a geometric series with ratio ζ raised to 2(h − i). For h ≠ i the ratio differs from one and its 256th power equals one, so the sum vanishes. For h = i all 256 terms equal one. The final scaling recovers precisely the original coefficient.

### Pointwise products and butterflies

Write ⊙ for multiplication of corresponding coordinates modulo q. Evaluation preserves multiplication because X²⁵⁶ + 1 vanishes at every r[j]. Consequently,

{math} T(ab) = T(a) ⊙ T(b),     ab = T^{−1}(T(a) ⊙ T(b)).

At any such root r the example from Section 2.1 gives (1 + r²⁵⁵)(1 + r) = r + r²⁵⁵. The constant disappears because r²⁵⁶ = −1. The same cancellation therefore occurs at every coordinate before the inverse transform.

A direct evaluation of every sum would still require quadratic work. The radix two factorisation instead combines pairs of entries in eight stages. The factor multiplying one member of the pair is a precomputed power of ζ, called a twiddle factor. {ref:butterflies} shows a forward pair and its matching inverse, with all operations reduced modulo q.

{figure:butterflies} Cooley–Tukey and Gentleman–Sande butterflies with the inverse scale deferred [2]

For inputs u and v and a twiddle θ, the forward outputs are u + θv and u − θv. Feeding those outputs to the matching inverse gives 2u and 2v. Deferring the factors of one half across eight stages explains the single scale factor of 1/256 in the inverse. The implementation can absorb signs into the twiddle table if it also uses the corresponding subtraction order.

### Arithmetic cost and memory order

Each stage combines 128 pairs. One transform thus needs 1,024 butterflies, with a separate final scaling for the inverse in the standard algorithm. A complete product starting from two coefficient arrays needs two forward transforms, 256 pointwise products and one inverse, or 3,072 butterflies plus the products and normalisation. Direct multiplication forms 65,536 coefficient products before collection. The transform changes the asymptotic work from O(n²) to O(n log n). A butterfly, a scalar product and a clock cycle represent different costs.

For the forward transform the distance between partners falls from 128 to one, halving at each stage. The inverse visits the distances in reverse order. A memory layout that supplies four consecutive coefficients easily may still require several reads for pairs separated by 128. Concurrent butterflies require both suitable banking and a schedule for writing results before they are read in a later stage.

Matrix multiplication offers a further saving. The entries of A are generated directly in transform order. The transformed input vector can be reused across rows, and the products within each row can be added before applying one inverse. This reduces the number of transforms required for a matrix product without changing the number of pointwise products.

## Polynomial sampling

SHAKE produces a reproducible stream of bytes for a given input. The sampler converts this stream to one of several distributions. In the following descriptions, ∥ denotes concatenation, B₁ and B₂ encode a nonnegative integer in one or two bytes with the least significant byte first, and H(U,L) denotes L bytes from SHAKE256 on input U. The sampling rules follow Algorithms 29 to 34 of FIPS 204 [2].

### Public matrix generation

ExpandA takes a 32 byte public seed ρ. For matrix position (i,j), it supplies ρ ∥ B₁(j) ∥ B₁(i) to RejNTTPoly. The column byte precedes the row byte. This ordering gives each entry its own 34 byte input and permits independent generation in any convenient order.

RejNTTPoly reads three bytes at a time from SHAKE128. It takes the low 23 bits as an integer v and keeps v only when v < q. Under a uniform input model, every retained value from 0 to q − 1 has the same probability. Reducing every candidate modulo q instead would give some values two possible inputs and others only one.

A polynomial needs at least 768 output bytes. The acceptance probability q/2²³ is close to one, yet a fixed allocation of 768 bytes fails whenever even one candidate is rejected. The 256 accepted entries already represent the transformed polynomial. Applying a forward NTT to these entries would change the intended matrix.

### Small secret polynomials

ExpandS appends B₂(j) to a 64 byte seed ρ′, assigning indices 0 through ℓ − 1 to s₁ and ℓ through ℓ + k − 1 to s₂. RejBoundedPoly reads the SHAKE256 output for each input in half bytes, low half first. For a half byte v the two rules are

{math} η = 2,     v < 15   ⇒   a = 2 − (v mod 5),

{math} η = 4,     v < 9   ⇒   a = 4 − v.

All other candidates are discarded. In the first case each result from −2 to 2 has three preimages. In the second each result from −4 to 4 has one. The respective acceptance probabilities are 15/16 and 9/16. Even with the same number of output coefficients, the required input traffic differs considerably. The sampler stops after 256 accepted values, ignoring any unused half of the final byte.

### Mask expansion and sparse challenges

ExpandMask uses a 64 byte seed ρ″ and counter κ. Polynomial j uses input ρ″ ∥ B₂(κ + j). Each unsigned field v is mapped to γ₁ − v, giving a uniform value from 1 − γ₁ to γ₁ inclusive. Since 2γ₁ is a power of two, every field is usable. Extracting 256 fields of 18 or 20 bits requires exactly 576 or 640 bytes per polynomial.

SampleInBall produces a challenge polynomial c with precisely τ nonzero coefficients, each equal to +1 or −1. Its input is the full challenge digest, denoted by D. The first eight bytes of SHAKE256 output supply sign bits. Starting with all coefficients zero, the sampler visits indices i from 256 − τ through 255. It draws bytes until a value j ≤ i appears, copies the old entry at j to i and writes the next sign at j.

Moving the old entry preserves the count even when j already contains a sign. This partial shuffle selects distinct occupied positions without bias under the uniform byte model. It consumes at least 8 + τ bytes and may require more. Unlike the independent matrix entries, successive updates of the challenge may access a position modified by a previous update.

## Rounding, decomposition and hints

### Compressing the public vector

Power2Round splits a canonical residue a into a multiple of 2ᵈ and a small signed remainder. The tie convention places the positive half interval in the lower group [2, Algorithm 35].

{math} a = 2^{d} a_{1} + a_{0},     −2^{d−1} < a_{0} ≤ 2^{d−1}.

For d = 13, the values 4,096 and 4,097 give the pairs (0, 4,096) and (1, −4,095). Each public high part fits in ten bits. Omitting the lower 13 bits of each coefficient of t saves 416 bytes per polynomial in the public representation. The signer retains these lower parts as t₀ in the private key.

### Splitting a signing coefficient

Signing needs intervals that join correctly around the modulus. Decompose uses α = 2γ₂ and m = (q − 1)/α. There are 44 high values in ML-DSA-44 and 16 in the other two sets. For canonical a, first take the unique remainder u congruent to a modulo α with −γ₂ < u ≤ γ₂.

{math} (a_{1},a_{0}) = ((a − u)/α,u)     if   a − u ≠ q − 1,

{math} (a_{1},a_{0}) = (0,u − 1)     if   a − u = q − 1.

The exceptional case joins the last interval to the first because q − 1 represents −1. For instance, the residue q − 1 decomposes as (0, −1). HighBits returns a₁ and LowBits returns a₀. Both operations apply independently to every coefficient of a vector [2, Algorithms 36–38].

### Correcting a high part

For a small adjustment δ, MakeHint(δ,a) returns one exactly when HighBits(a + δ) differs from HighBits(a). A change of magnitude less than γ₂ can cross at most one interval boundary. The low part at the receiver identifies which boundary could have been crossed. Given Decompose(a) = (a₁,a₀), UseHint leaves a₁ unchanged for a zero hint. For a one it returns

{math} (a_{1} + 1) mod m     if   a_{0} > 0,

{math} (a_{1} − 1) mod m     if   a_{0} ≤ 0.

For example, a = γ₂ has high part zero and positive low part γ₂. Adding one changes the high part to one. The receiver can recover that new high part using the single hint bit and the sign of the remainder. The bit does not reveal the full adjustment [2, Algorithms 39–40].

## Encoding and decoding

The algorithms operate on vectors, whereas a public key, private key or signature is a byte string. The encoders place successive coefficient fields in increasing index order, starting with the least significant bit of each field. For a signed interval with upper endpoint b, the encoder stores b − a for coefficient a. The inverse mapping restores the signed value. Packed bytes must be identical wherever they enter a hash.

Let e denote the bit length of 2η and p the bit length of 2γ₁ − 1. A polynomial with b bits per coefficient occupies 32b bytes. {ref:encoding} derives the lengths in {ref:parameters} from the component fields [2, Algorithms 16–28].

{table:encoding} Encoded objects in transmission order and their lengths
| Object | Fields in order | Length (bytes) |
| Public key, pk | Matrix seed ρ, rounded vector t₁ | 32 + 320k |
| Private key, sk | ρ, private seed K, public key digest tr, s₁, s₂, t₀ | 128 + 32e(ℓ + k) + 32dk |
| Signature, σ | Challenge digest D, response z, hint h | λ/4 + 32pℓ + ω + k |

An ML-DSA-65 signature, for example, contains a 48 byte digest, five response polynomials of 640 bytes each and 61 hint bytes. Its 3,309 bytes occupy 414 transfers on a 64 bit interface, with five valid bytes on the last transfer. Counting the remaining three bytes as part of the signature changes its length and can invalidate a correct result.

The hint encoder lists the indices of nonzero entries in each polynomial and reserves ω bytes for these indices. The final k bytes give cumulative end positions. A canonical encoding has nondecreasing ends no greater than ω, strictly increasing indices within each polynomial and zero padding in the unused index bytes. A decoder must reject any violation. Without these rules several byte strings could describe the same polynomial hint.

## Key generation

A uniformly random 32 byte seed ξ determines a key pair for a given parameter set. The dimensions enter the initial expansion in row then column order. This ordering differs from the column then row indices used to generate an individual entry of the matrix. The expansion produces three consecutive strings of 32, 64 and 32 bytes respectively [2, Algorithm 6].

{math} ρ ∥ ρ′ ∥ K = H(ξ ∥ B_{1}(k) ∥ B_{1}(ℓ),128)

As {ref:keys} shows, the matrix and secret vectors can now be generated independently. Write T(A) for the matrix of transformed entries returned by ExpandA. For a transformed matrix and vector, ⊙ below includes summation across each row after multiplying corresponding coordinates.

{math} T(A) = ExpandA(ρ),     (s_{1},s_{2}) = ExpandS(ρ′)

{math} t = T^{−1}(T(A) ⊙ T(s_{1})) + s_{2}

{math} (t_{1},t_{0}) = Power2Round(t)

{figure:keys} Dependencies in key generation, derived from FIPS 204, Algorithm 6 [2]

Once a row has been rounded, its high part can enter the public key in the required order. The low part must remain available for the private key. The final dependency is the hash of the exact public key bytes.

{math} pk = pkEncode(ρ,t_{1}),     tr = H(pk,64)

{math} sk = skEncode(ρ,K,tr,s_{1},s_{2},t_{0})

Storing tr lets the signer bind a message to the public key without receiving that public key again. The verifier has the public key and can reproduce tr. The private seed K serves a separate purpose in generating the signing masks.

## Signature generation

### Preparing the message and masks

For pure ML-DSA, a context ctx is a public byte string of at most 255 bytes identifying the application. The leading zero byte selects the pure message format. Its inclusion and the explicit context length make the boundary between the context and the message M unambiguous [2, Algorithms 2 and 7].

{math} M′ = B_{1}(0) ∥ B_{1}(|ctx|) ∥ ctx ∥ M

After decoding the private key the signer forms the 64 byte message representative μ and a 64 byte private mask seed ρ″.

{math} μ = H(tr ∥ M′,64),     ρ″ = H(K ∥ rnd ∥ μ,64)

The default randomised procedure, described as hedged signing in FIPS 204, takes 32 fresh random bytes for rnd. The deterministic variant supplies 32 zero bytes. In either case the remaining computation is deterministic for fixed inputs. The seed ρ″ stays fixed across the attempts of one signing operation. The counter κ distinguishes the masks.

### Forming a candidate

Initialise κ to zero. The signer samples y, forms w = Ay and keeps its high part w₁. The following equations use ring products for readability. The transform implementation is the same row calculation developed in Section 2.5.

{math} y = ExpandMask(ρ″,κ),     w = Ay,     w_{1} = HighBits(w)

The challenge binds the message to the encoded high parts of all rows. The encoding uses six bits per coefficient when there are 44 possible high values and four when there are 16. The digest D is the value written as c̃ in FIPS 204. It differs from the sparse polynomial c derived from it.

{math} D = H(μ ∥ w1Encode(w_{1}),λ/4),     c = SampleInBall(D)

{math} z = y + cs_{1},     r_{0} = LowBits(w − cs_{2})

The verifier will receive z. If y were drawn from a bounded interval and every z were released, the endpoints of the response distribution would shift with cs₁. Excluding the boundary region limits this dependence. A second check keeps the low part of w − cs₂ sufficiently far from a rounding boundary for verification to recover the required high part.

### Conditions for another attempt

For a polynomial vector v, write ‖v‖∞ for the largest absolute centred coefficient over all its polynomials. Let wt(h) count the one bits of the hint. {ref:retries} shows the order of the tests. If either first test fails, no hint need be computed.

{figure:retries} Data retained and work repeated in the signing loop, derived from FIPS 204, Algorithm 7 [2]

The first pair of rejection conditions is

{math} ‖z‖_{∞} ≥ γ_{1} − β     or     ‖r_{0}‖_{∞} ≥ γ_{2} − β.

If both quantities are below their limits, form the product v = ct₀, the value a that the verifier will obtain and the correction hint h.

{math} a = w − cs_{2} + v,     h = MakeHint(−v,a)

The remaining rejection conditions are

{math} ‖v‖_{∞} ≥ γ_{2}     or     wt(h) > ω.

Equality causes rejection in each magnitude test. A hint of weight exactly ω is permitted. After a rejection the next attempt uses κ + ℓ in place of κ, so none of the previous mask indices is reused. An accepted attempt returns σ = sigEncode(D,z,h). The signing counter advances by ℓ per loop iteration in Algorithm 7, including the final iteration.

Let J be the number of attempts, P the preparation cost and E the cost of encoding and returning the result. Let Cⱼ count the work actually executed in attempt j including any transition to another attempt. With all terms measured in clocks and each clock counted once,

{math} C_{sign} = P + Σ_{j=1}^{J} C_{j} + E.

An early rejection avoids work on v and h. Consequently, multiplying the cost of a successful attempt by an average retry count gives a misleading latency estimate. A best case measures a short successful path. A workload average also depends on how many attempts fail and where they fail.

## Signature verification

### Reconstructing the challenge input

The verifier first checks the lengths of the public key and signature and the permitted context length. It decodes pk and σ, rejects malformed hints and requires ‖z‖∞ < γ₁ − β. It computes tr = H(pk,64), derives μ using the same formatted message, regenerates T(A) from ρ and obtains c from the received D. Its public calculation is [2, Algorithms 3 and 8]

{math} a′ = Az − c 2^{d} t_{1}.

To see why this expression is useful, substitute the response z = y + cs₁ and the rounding identity 2ᵈt₁ = As₁ + s₂ − t₀. All products in the derivation are in the polynomial ring.

{math} a′ = A(y + cs_{1}) − c(As_{1} + s_{2} − t_{0})

{math} a′ = Ay + cAs_{1} − cAs_{1} − cs_{2} + ct_{0}

{math} a′ = w − cs_{2} + ct_{0} = a

The terms containing s₁ cancel because the scalar polynomial c commutes with each matrix entry. The remaining ct₀ explains the hint. The verifier used the rounded public vector and consequently obtained a rather than w − cs₂. The signer checked ‖ct₀‖∞ < γ₂ and formed the hint for the adjustment −ct₀. UseHint can therefore recover HighBits(w − cs₂).

The second part of the argument accounts for s₂. Each coefficient of cs₂ has magnitude at most β. Since ‖r₀‖∞ < γ₂ − β, adding cs₂ back to w − cs₂ cannot move its low part across an interval boundary. This also holds at the wrap around zero under the exceptional rule in Section 2.7. Hence

{math} UseHint(h,a′) = HighBits(w − cs_{2}) = HighBits(w).

### Acceptance and failure

The verifier encodes these corrected high parts in the original order and computes a fresh challenge digest.

{math} D′ = H(μ ∥ w1Encode(UseHint(h,a′)),λ/4)

Acceptance requires D′ = D in addition to the length, decoding and response checks. The derivation explains why an honestly generated signature verifies. It is a correctness argument and does not establish that forgery is infeasible.

An invalid hint can be detected during decoding. A signature with a valid encoding but an incorrect digest may require the complete matrix calculation. Verification latency consequently depends on the mix of valid signatures and the points at which invalid inputs are rejected. A comparison must state that mix.

## Computational implications for hardware

The matrix product illustrates the limits of parallel execution. For ML-DSA-87 a row requires seven transformed polynomials from the matrix. At 256 coordinates per polynomial, a datapath handling four pointwise products per clock would require at least 448 issue clocks per row. The same row needs at least 5,376 bytes from SHAKE128, or 672 transfers over a single 64 bit stream. These are lower bounds on different activities. Adding them would count any overlap twice.

Generating matrix entries during earlier work can build a lead over the arithmetic unit. Sustaining that lead requires free storage and a write port at the appropriate time. The opposite constraint appears at the challenge hash. It can absorb a completed row while following rows are still being calculated, but it cannot supply the challenge until the final row has entered the hash in order. A faster multiplier alone cannot remove either dependency.

The balance also changes between operations. Key generation transforms a secret vector once and adds a small polynomial to each completed row. Verification can subtract the transformed public key contribution from the accumulated row before applying the inverse transform. Signing reuses the transformed secrets, but each retry introduces a new mask. Retaining transformed data consequently has a different value in each schedule.

The same dependencies define useful verification boundaries. For example, if two rows finish in a different order, their encoded bytes must still reach the challenge hash in the prescribed order. A failed attempt must leave no partial hint or response in the signature that is eventually returned. Comparing each interface against the corresponding algorithmic quantity helps distinguish an arithmetic error from an error in data movement.

Chapter 3 examines how published implementations allocate storage and schedule this work. Chapter 4 explains how the accelerator implements these choices. Chapter 5 describes how the resulting hardware was tested.

## References

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[19] L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: A Lattice-Based Digital Signature Scheme,” IACR Trans. Cryptogr. Hardw. Embed. Syst., vol. 2018, no. 1, pp. 238–268, 2018. https://doi.org/10.13154/tches.v2018.i1.238-268

[20] S. Bai, L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: Algorithm Specifications and Supporting Documentation,” version 3.1, Feb. 2021. https://pq-crystals.org/dilithium/data/dilithium-specification-round3-20210208.pdf

[21] National Institute of Standards and Technology, “FIPS 204 Potential Updates,” July 2026. https://csrc.nist.gov/files/pubs/fips/204/final/docs/fips-204-potential-updates.xlsx

[22] K. A. Jackson, C. A. Miller, and D. Wang, “Evaluating the Security of CRYSTALS-Dilithium in the Quantum Random Oracle Model,” in Advances in Cryptology, EUROCRYPT 2024, LNCS, vol. 14656, 2024, pp. 418–446. https://doi.org/10.1007/978-3-031-58751-1_15
