# FPGA Architecture and Verification

The first word of the public key left the accelerator 55 clocks after it accepted a Level 5 key generation request. The last secret key word followed at clock 11,781. Between these events the accelerator generated 56 matrix polynomials, transformed seven secret polynomials and processed eight rows of results. The first word could leave so early because it contained part of the public seed. Its value was known before the first matrix product was complete.

This observation, taken from test group 3, case 51, illustrates the design principle developed in this chapter. The controller can release individual tasks as soon as their inputs and storage are available. Work that depends on a complete row waits for that row. Work that depends only on the seed can begin much earlier. The hardware study follows these dependencies from the external command to the last result and examines their effect on execution time.

## Design objectives and system architecture

### The boundary of the accelerator

The accelerator implements the three parameter sets of ML-DSA defined in FIPS 204 [2]. Levels 2, 3 and 5 correspond to ML-DSA-44, ML-DSA-65 and ML-DSA-87 respectively. The performance objective is to reduce the time required to generate a key pair, sign a message or check a signature. Each request supplies its own input material. In particular, a signing request supplies an encoded secret key. The time spent decoding that key and preparing its polynomials forms part of the signing result. This choice allows consecutive requests to use different keys without requiring an external store of transformed secrets.

The three operations share a single datapath. Implementing them as three independent circuits would allow different requests to run simultaneously, but would also replicate the units that perform most of the computation. Here the opportunity for parallel work lies within a request. While the multiplier processes one row, a sampler can prepare a later matrix entry and another unit can finish rounding an earlier row. The design uses the same arithmetic hardware again when the next request selects a different operation.

{figure:system} Organisation of the complete accelerator and the connections to shared memory

The three controllers in {ref:system} describe different schedules for the same hardware. The top controller accepts a command on the clock edge at which the sender presents a valid request and the accelerator signals readiness. It records which controller owns the datapath. A request from that controller specifies the operation required of an engine, its operands or memory locations and the destination of its result.

The response has two distinct purposes. Acceptance tells the controller that the engine has taken responsibility for the work. Completion tells it when the result can be used. Between those events the controller can issue work to a different engine. The distinction is particularly important for the sampler, since accepting a seed gives no guarantee that its 256 coefficients are already in memory.

{table:interfaces} External transfers for a single request
| Interface | Contents | Condition for use |
| Command | Operation, level, 16 bit identifier and operation specific fields | Accepted when the core and its shared units are idle |
| Key generation | 256 bit seed in the command | Public key followed by secret key on a 64 bit output |
| Signing | 256 bit randomness field, secret key and message data | Key and message frames enter on the signing stream |
| Verification | Public key, signature and message data | Three input frames and a decision at completion |
| Result | Status, job identifier and operation specific information | Accepted when both completion signals are asserted |

A 64 bit transfer can carry up to eight bytes. A byte count indicates how many bytes belong to the object, and the word index and final marker identify its position. This matters at the end of a signature. An ML-DSA-65 signature occupies 3,309 bytes, so 413 complete words carry the first 3,304 bytes and five bytes of the next word complete the signature. Including the unused three bytes would change its encoded length.

The identifier in {ref:interfaces} belongs to the external request. The controller also tracks the smaller tasks that it issues internally. For example, the two hash cores can finish sampling jobs in a different order from their launch order. A returned identifier selects the outstanding task whose destination may now be released to the next consumer.

### Completion and recovery

The top controller checks that the completing operation has the expected identifier and that the shared hardware is idle. It presents the result until the receiver accepts it. A short retirement phase then returns ownership to the idle state. The interval to acceptance of the result and the interval between consecutive accepted commands are consequently different measurements.

Three outcomes are important for the caller. A correctly processed verification request can return a negative decision. An invalid command, such as a reserved parameter code, produces an error report. A failure of internal ownership, such as a completion with the wrong job identifier, prevents further normal transfers and requires reset. Keeping these outcomes distinct prevents an internal failure from being interpreted as an ordinary invalid signature.

## Shared computational units

### Keccak and the dual hash engine

In key generation, the public seed determines the matrix and a separate seed determines the small secret coefficients. Many of these calculations differ only in a pair of index bytes. The hash engine can therefore start a second calculation while the first is updating its state. The result of either calculation must still reach the correct destination.

{figure:keccakpath} Assignment of independent SHAKE requests and separation of the output paths

Each core in {ref:keccakpath} holds a 1,600 bit state arranged as 25 lanes of 64 bits. Incoming bytes are combined with the portion of the state used for input and output. At the end of a message the core inserts the suffix and padding required by SHAKE. A permutation updates the entire state before output begins [5].

The five transformations within a Keccak round form a single path between state registers. Column parities mix information across the state. The lanes are rotated and moved to new positions, a nonlinear operation combines adjacent lanes, and a round constant changes the first lane. The circuit uses the same round hardware 24 times. This gives a permutation cost of 24 clocks and avoids building 24 copies of the round.

{table:rateshw} Work for one full output block with a 64 bit transfer path
| Function | Bytes per block | Words per block | Permutation clocks | Typical use in this core |
| SHAKE128 | 168 | 21 | 24 | Public matrix |
| SHAKE256 | 136 | 17 | 24 | Secrets, masks, challenges and digests |

The block lengths in {ref:rateshw} follow from the SHAKE rates [5]. A matrix polynomial needs at least 768 bytes to form 256 candidates of three bytes each. Four SHAKE128 blocks supply only 672 bytes. A fifth block is therefore necessary even if every candidate is accepted. The sampler can stop as soon as it obtains the last coefficient, so the fifth block need not be consumed in full.

One input stream supplies the two cores. The dispatcher prefers the next core in turn and can use the other if the preferred one is occupied. A spacing counter enforces a minimum separation of 26 clocks between launches. The preceding input must also have finished. The interval is therefore a lower bound on launch spacing. It is independent of the 24 rounds required by a permutation.

At the output, both cores can have data available on the same clock. The arbiter selects one eligible word and alternates priority when both can proceed. If the receiver pauses, the arbiter holds its selection until the word transfers. This preserves the association between the data and the source core.

Sampled data travel through two holding slots. If both are occupied by different streams and the older word cannot move, the other word can advance when its own context has room. A word cannot pass an earlier word of the same stream. This rule allows one calculation to continue while the other is waiting for storage.

A digest uses a different return path. The adapter holds the first 64 bit word from a core and pairs it with the next word from that core. It reports the number of valid bytes when the result ends. This is the origin of the 128 bit internal digest interface. The underlying Keccak output and the sampler input each carry 64 bits per transfer.

{table:hash} Keccak activity during three key generation requests, in clocks
| Level and case | Only core 0 | Only core 1 | Both cores | Neither core | Total interval |
| 2, group 1 case 1 | 205 | 684 | 2,995 | 856 | 4,741 |
| 3, group 2 case 26 | 279 | 1,031 | 5,036 | 1,143 | 7,490 |
| 5, group 3 case 51 | 1,397 | 498 | 8,423 | 1,466 | 11,785 |

The activity counters in {ref:hash} sample the clocks strictly between the accepted start and completion edges. Each row therefore accounts for one clock fewer than the total interval. In the Level 5 trace both cores were busy for 8,423 clocks. At least one was busy for 10,318 clocks. These counts include absorption, permutation, output and time waiting for a receiver. They measure concurrent use of the cores and do not imply that two words left the arbiter on each clock.

### Sampling and coefficient delivery

A SHAKE result is a sequence of bytes. The calculation that requested it determines how those bytes become coefficients. The matrix requires values distributed over the full modulus. The secret vectors need small signed values, and the mask requires wider signed values. A challenge instead requires a specified number of nonzero positions with signs. The hardware shares the input and output paths while preserving the different acceptance rules [2].

{figure:sampling} Sampling paths and the two representations written to polynomial memory

Each context in {ref:sampling} retains its own partial input, coefficient count and destination information. A collector can hold 32 coefficients per context. Before a group enters the extraction pipeline, the control logic allows for values already in flight. Otherwise a word admitted while space appeared available could arrive after an earlier group had filled that space.

For the matrix, three successive input words contain 24 bytes. The first eight bytes provide two complete candidates and two spare bytes. The next eight bytes complete three more candidates and leave one byte. The third word supplies the last three candidates. The extractor takes the lower 23 bits of each candidate and discards values at or above 8,380,417. Compaction closes the gaps left by rejected values without changing their order.

This repeating pattern of two, three and three candidates gives eight candidates every three accepted input words. A polynomial therefore needs at least 96 such words. A pointwise multiplication consumes the same polynomial in 64 groups of four coefficients. Even an uninterrupted stream of acceptable candidates cannot supply a new polynomial every 64 clocks on this interface. The schedule must use time during other calculations to build up a supply of matrix entries.

{table:samples} Sampling rules and resulting storage for one polynomial
| Source | Rule applied to the input | Stored representation |
| Public matrix | Three bytes per candidate, with a range check | 64 words of four residues |
| Secret, Levels 2 and 5 | Accept nibbles below 15 and map into −2 to 2 | 16 words of sixteen signed fields |
| Secret, Level 3 | Accept nibbles below 9 and map into −4 to 4 | 16 words of sixteen signed fields |
| Mask | Unpack 18 bits at Level 2 or 20 bits at Levels 3 and 5 | 64 words of four residues |
| Challenge | Choose 39, 49 or 60 distinct signed positions | 64 words of four residues |

The secret path in {ref:samples} uses the lower 64 bits of a memory word to hold sixteen signed values. The writer rearranges these values into groups needed by the first transform stage. This additional step reduces the number of words used for each small polynomial and removes the need for a separate pass to rearrange the full coefficient array.

For the challenge, the first eight bytes supply signs. Subsequent bytes select positions from a growing interval. When a chosen position already contains a value, the circuit moves that value to the new position before writing the sign. This preserves the required number of nonzero entries. The local memory returns four coefficients at a time and can clear the group during readout. A complete scan then requires 64 accepted groups. The selection and movement of positions take additional clocks.

The writer also handles polynomials decoded from the supplied key or signature. An ordinary result occupies four coefficient lanes. A short burst option lets a mask writer release a bank after four words instead of retaining it for a longer transfer. The writer checks the job identifier, all 256 coefficients, the expected word count and any pending writes before reporting completion. The memory scheduler also preserves the order of conflicting accesses. The last accepted sample and the first safe read are separate events.

{table:jobs} Sampler job duration in the 15 case diagnostic, in clocks
| Kind | Jobs | Minimum | Median | Maximum |
| Matrix | 510 | 237 | 249 | 1,919 |
| Secret | 34 | 155 | 184 | 411 |
| Mask | 32 | 316 | 341 | 1,952 |
| Challenge | 12 | 298 | 342.5 | 394 |

Each interval in {ref:jobs} begins when the sampler accepts a job and ends when the receiver accepts its status. It includes time waiting for bytes and for space downstream. It can therefore include delays in the writer and does not measure the extractor in isolation. The long intervals for individual matrix and mask jobs cannot be assigned to rejection sampling alone. Mask extraction uses fixed width fields, yet its longest observed interval also exceeded 1,900 clocks.

### Polynomial arithmetic and the NTT

The arithmetic engine has to perform two quite different tasks. During a transform it combines coefficients separated by a distance that changes at each stage. During multiplication it combines coefficients at corresponding positions in two polynomials. The design uses the same four butterfly units for both tasks. Most of the difference lies in the way the operands reach them and the order in which their results return to memory.

{figure:nttpath} Four butterfly units with shared operand selection and result ordering

An issue is the event at which the arithmetic pipeline accepts its next group of operands. A forward transform begins with two words separated by 32 word addresses. The first pair contains coefficients 0 to 3 and 128 to 131. Each of the four butterfly units therefore receives a pair separated by 128 positions. The next two words supply the next four pairs. After 32 issues the circuit has processed all 128 pairs of the first stage.

The next stage needs a different pairing. Writing every intermediate polynomial to the shared banks would make other units wait for those same ports. Instead, the transform keeps the intermediate words in three first in, first out queues with capacities of 32, 32 and 16 words. The stage and issue counters determine which lanes are paired, which queue receives each word and which roots of unity are read from the twiddle table. Only the first input and the final result have to cross the shared bank interface for an ordinary transform.

The organisation in {ref:nttpath} draws on the four butterfly schedule described by Ni et al. [17]. The queue controls, bank transfers and handling of delayed results were implemented for this datapath. A tag moves alongside the arithmetic and retains the destination and ordering of the issued pair. By the time that pair returns, the issue counter may already describe another stage.

The forward butterfly uses one modular product for both outputs. If the inputs are a and b and the current twiddle is ζ, the circuit first forms u. It retains twice the first operand so that it can recover the second result v from the first.

{math} u = (a + bζ) mod q,     v = (2a − u) mod q

Substituting a + bζ for u gives v = a − bζ modulo q. The second path therefore needs only a delayed copy of 2a and a modular subtraction.

For the inverse butterfly the product uses the difference of the inputs, while the companion path forms their sum. Each output is divided by two in modular arithmetic. For an even residue the circuit shifts right once. For an odd residue it adds the odd modulus before shifting, which preserves the residue and makes the numerator even. Eight inverse stages apply a total scale of 1/256. The final scaling step described in Chapter 2 is thus distributed across the stages.

The reduction circuit makes use of the form of the modulus. Since q equals 8,380,417, a contribution at bit 23 has the same residue as 8,191. Splitting the upper part into smaller fields allows the multiplier result to be reduced with shifts and additions. For the internal product P the two expressions below give the split and the equivalent residue.

{math} P = a + 2^{23}(l + 2^{10}h) + 2^{46}t

{math} P ≡ a + 8191l + 7167h + 49145t   (mod q)

Here a contains the lowest 23 bits and l contains the next ten. The field h completes the next 13 bits and t holds the remaining high bits. The circuit registers the partial sums, combines them and folds the remaining upper bits a second time. The resulting range permits a final conditional subtraction of q. The Artix implementation maps the product path of each butterfly to two DSP blocks.

The first forward stage has a useful special case. The small secrets contain only values from −4 to 4 across the supported parameter sets. The first twiddle is fixed at 4,808,194. The product for each possible secret coefficient can therefore be selected from nine known residues. The compact input path combines that product with the other operand and places the sum and difference in the order needed for stage two.

{table:issues} Arithmetic issue counts for one polynomial with no stalls
| Operation | Work per issue | Issues | Additional work outside the issue count |
| Forward NTT | Four butterflies | 256 | First reads, pipeline drain and result transfers |
| Inverse NTT | Four butterflies | 256 | Final writes and retirement, with scaling inside the stages |
| Small secret transform | Four butterflies after the lookup | 224 | Compact input, first stage arithmetic and pipeline drain |
| Pointwise product | Four products | 64 | Operand alignment, optional accumulation and completion |

The difference of 32 issues in {ref:issues} applies to one eligible secret. Seven first vector secrets in Level 5 key generation avoid 224 ordinary butterfly issue clocks in total. This is a count of work moved into the compact input path. It would overstate the benefit to subtract all 224 clocks from the end to end time without accounting for the input schedule and other work running alongside it.

The transfer unit also accepts a whole matrix row as one command. The first term starts the sum. Each later term reads the existing sum and adds its product before writing the updated word. The unit retains the accumulator destination for the row, but releases a matrix slot when the final input word of that term enters the engine. It waits at a term boundary if the next polynomial is unavailable or the previous reads have yet to retire.

### Coefficient processing, packing and hints

The NTT returns residues in groups. The next operation often needs two results from the same group, such as the high part for a public key and the low part for a secret key. The Process unit keeps these related results together until the transfer unit can direct them to their respective destinations.

{figure:processing} The Process datapath and the destinations of a coefficient group

Four lanes accept four coefficients per transfer. A group carries an operation tag and parameter selection through four registered stages. When the following unit cannot accept a result, the stored data and their control information remain associated. At full input rate a polynomial occupies 64 accepted groups. Extra clocks arise from obtaining operands, filling and emptying the pipeline and returning the results.

{table:process} Operations combined within a single pass through Process
| Operation | Work performed on one group | Destination or decision |
| Key generation | Add the second secret and apply Power2Round | Store low parts and pack the public high parts |
| Signing commitment | Separate each coefficient into high and low parts | Store the low parts and pack the high parts for hashing |
| Signing residual | Subtract the challenge product and check the bound | Retain the difference or reject this attempt |
| Signing hints | Check the correction term, add it and form hint bits | Supply positions to the hint encoder |
| Verification | Apply the decoded hint while extracting high parts | Pack the reconstructed commitment |

In the first operation in {ref:process}, adding the second secret and rounding the result in one pass avoids storing the unrounded sum. The high part occupies ten bits per coefficient, so a row produces 2,560 bits or 40 complete output words. The low part remains available in full coefficient form until the secret key is packed. The input to each calculation is shared even though the two results leave in different formats.

The decomposition used during signing has a different interval at Level 2. The interval is 190,464 at Level 2 and 523,776 at Levels 3 and 5. Both constants have useful binary forms. The first equals 93 times 2¹¹, and the second equals 2¹⁹ − 2⁹. The circuit estimates the high part with fixed shifts and additions, forms the corresponding multiple and subtracts it from the original coefficient. It then corrects the residual at the wrap around the modulus.

The high part has 44 possible values at Level 2 and 16 at the other levels. Each Level 2 row consequently needs 24 words of 64 bits, whereas each Level 3 or Level 5 row needs 16. Four rows of 24 words and six rows of 16 words both occupy 96 words. This explains why different parameter sets can require the same amount of storage for the encoded commitment.

A hint tells the verifier whether the high part needs a correction. The signing circuit inspects four hint bits together. Each set bit is assigned an output position by counting the set bits in earlier lanes and adding the number already emitted. If only lanes zero and three are set, their indices occupy two adjacent bytes even though their coefficients are three positions apart. The encoder records a cumulative count after each row.

On verification, the decoder checks the row counts, the order of the positions and the unused bytes. It reconstructs the masks that accompany successive groups. Process then increments or decrements the high part where a hint is present, using the sign of the low part to select the direction. The correction wraps over 44 or 16 values as appropriate. This places the reconstructed high parts directly on the packing path shown in {ref:processing}.

## Memory organisation and operation scheduling

### Bank layout and access control

The coefficient store contains four logical banks. Each bank holds 1,024 words of 92 bits, and each word holds four 23 bit residues. The memory therefore provides 64 full polynomial slots. Compact secrets and encoded fields use the lower 64 bits of the same words. The logical capacity excludes the queues, twiddle storage, local challenge memory and any unused bits in the underlying FPGA memory blocks.

{math} 4 × 1024 × 92 = 376832 bits = 47104 bytes

At Level 5 the public matrix alone would require 56 of the 64 slots if stored in full. Only eight would remain for both operands, transformed secrets, the running sum and intermediate results. The controller therefore produces the matrix in order and reuses a circular set of slots. A slot passes through three conditions. It is reserved before generation starts, becomes ready when the writer reports completion and becomes free after its last word has been consumed.

{figure:bankport} Admission, ordering and readback for one dual port bank

The memory router in {ref:bankport} has three clients. The NTT and sampler writer each have a connection. Process shares the third connection with direct transfers requested by the active controller. A command identifies the banks required together on a particular port group. The router considers a command eligible when the requested lanes are available. Rotating priority selects among eligible clients. The selected owner remains associated with each granted lane so that data and completion responses return to the correct client.

Within each bank, port A and port B each have a queue of two requests. Suppose port A has an older write to word 40 and port B requests a read from word 40. Allowing the read to bypass the write would return a value from the previous use of that slot. The age comparison holds the read until the write can proceed. A read of an unrelated address can proceed independently. For simultaneous arrivals the ordering rule places A before B.

A registered read response and one extra holding position per port absorb a brief pause by the consumer. The queue compares addresses, validity and access type while the 92 bit data remain in separate storage. This limits the amount of information that must pass through the collision checks.

{table:map} Logical word addresses during key generation
| Bank | Word addresses | Contents and lifetime |
| 0 or 1 | 64j to 64j + 15 | Compact first secret j. Pairs of polynomials alternate banks, starting in bank 0. |
| 0 | 448 to 959 | Compact second secrets at intervals of 64 words |
| 0 | 960 to 1,023 | One inverse result until addition and rounding finish |
| 1 | 0 to 63 | Running sum of the current matrix row |
| 1 | 576 to 895 | Up to eight packed public rows of 40 words each |
| 2 | 0 to 447 | Transformed first secret vector |
| 2 | 512 to 1,023 | Low parts retained for the secret key |
| 3 | 0 to 575 | Nine reusable matrix slots |

The ranges in {ref:map} describe maximum allocations. For example, j starts at zero, so the first two compact polynomials use bank 0 at addresses 0 and 64. The next two use bank 1 at 128 and 192. The accumulator in bank 1 can therefore occupy addresses 0 to 63 without destroying compact secrets required later for the key output.

{table:reuse} Reuse of the four banks in signing and verification
| Bank | Signing | Verification |
| 0 | First secret then mask at 0 to 447. Low commitment rows replace consumed masks. Second secret at 448 to 959. Scratch at 960. | Shifted and negated public rows at 448 to 959. Challenge and inverse scratch at 960. |
| 1 | Accumulator at 0, low secret rows from 64. The eighth low commitment row reuses address 0 after the final accumulation. | Accumulator at 0, decoded hints from 64 and packed reconstructed rows from 576. |
| 2 | Transformed first secret at 0, transformed mask at 448 and packed high parts at 896. Products later reuse words 448 to 575. | Response vector from 0, with its transform in place. Transformed challenge at 896. |
| 3 | Matrix ring, then response at 0, transformed challenge at 448 and residual rows at 512. | Matrix ring released one term at a time. |

The signing and verification schedules in {ref:reuse} allow nine matrix slots at Levels 2 and 3 and sixteen at Level 5. During signing, storing a low commitment row over a mask is safe because the transformed mask remains in bank 2. The response can therefore be formed later without reading the original mask again. At Level 5 there are eight rows but only seven mask slots. The last row uses the space released by the accumulator.

The distinction between a logical address and its lifetime also explains how the design accommodates a large change in working data after the challenge is known. Bank 3 initially supplies the matrix. Once the last term has been consumed, the same 1,024 words can hold seven response polynomials, one transformed challenge and eight residual polynomials. These occupy exactly 448 + 64 + 512 words.

### Operation controllers

The schedule is easiest to follow by considering what each controller is waiting for. In key generation, a matrix entry may still be arriving when the arithmetic unit finishes the previous product. In signing, a failed bound check changes which results are still needed. In verification, a malformed signature can make the rest of the calculation unnecessary. The controllers respond to these events at different points in the same datapath.

Key generation begins by expanding the 32 byte input seed together with the dimensions of the selected matrix. This produces the public seed ρ, the seed for sampling the secrets and the secret value K. The first four words of the public key carry ρ. The controller can offer them to the caller while it schedules sampling for the two secret vectors and the matrix.

The first secret vector, s₁, is needed in every matrix row. Each completed polynomial can enter the compact transform path independently. The second vector, s₂, is different. Its first polynomial is needed only after the first row has returned from the inverse transform. The producer can therefore give matrix entries a lead while reserving time to generate each second secret before its row needs it.

Consider the first row at Level 5. Seven matrix entries meet seven transformed secrets in succession. The arithmetic unit accumulates their products in bank 1. The inverse transform places the row in bank 0, where Process can add the corresponding s₂ polynomial and separate the result into high and low parts. The accumulator is now available to begin the next row. The next inverse must wait until Process has finished with the previous contents of its destination.

The packed high parts form the remainder of the public key. The output circuit can queue up to eight packed words at a time and forward them while preserving the complete row in bank 1. If the receiver pauses, the controller uses its count of transferred words to resume from memory. The hash of the public key must cover exactly the seed and all the packed rows in order. The controller can start hashing the first 100 words during the final inverse transform if the earlier row processing and sampling jobs have finished, the inverse has released its source and the caller has accepted those words. These 100 words comprise the seed and 96 words from the packed rows. If the conditions are not met, the circuit reads the complete packed part from memory instead. The resulting digest, tr, must be available before the secret key can be completed. The secret key contains ρ, K, tr, the two secret vectors and the low parts of the rows [2].

{table:keytime} Key generation clocks for the three diagnostic requests
| Controller activity | Level 2 | Level 3 | Level 5 |
| Seed expansion | 54 | 54 | 54 |
| Wait for s₁ and transform it | 1,204 | 1,486 | 1,948 |
| Obtain and accumulate matrix terms | 1,345 | 2,837 | 5,518 |
| Invert rows and finish row processing | 1,271 | 1,760 | 2,387 |
| Complete public output and hashing | 210 | 415 | 620 |
| Encode and send the secret key | 656 | 937 | 1,257 |
| Completion boundary | 1 | 1 | 1 |
| Total clocks | 4,741 | 7,490 | 11,785 |

Each clock in {ref:keytime} is assigned to the state occupied by the main key generation controller. For Level 5, the 56 products account for 56 × 64 = 3,584 arithmetic issues. The controller spends 5,518 clocks obtaining and accumulating the terms. The difference of 1,934 clocks includes waiting for operands, starting rows, changing terms and completing transfers. Increasing the multiplier count would leave these other costs in place unless the supply of data also changed.

Signing starts with an encoded secret key. As the decoder completes a polynomial, the transform unit can begin preparing it while the input circuit receives later parts of the key. The small secret vectors use the compact first stage. The larger low parts, t₀, use the ordinary transform. These transformed secrets are retained for the whole request. A second attempt to sign the same message therefore avoids decoding and transforming the key again.

The controller combines tr with the formatted message to obtain the message representative μ. It then combines K, the supplied randomness and μ to derive the seed for the mask vector y. At Level 5, available matrix storage allows the producer to begin preparing the first row while this work is in progress. The mask depends on the signing attempt, whereas the matrix depends only on ρ. The controller regenerates matrix entries on a retry because the earlier entries have given up their space to the response and residuals.

For each completed row of the product Ay, Process stores the low part w₀ and packs the high part w₁. The packed rows have two uses. They enter the hash with μ to form the challenge, and they provide the high parts needed to generate hints later. Once matrix sampling has released the hash path, the controller can supply completed rows in order without waiting for all outstanding row processing to finish. The challenge sampler then turns the digest into a sparse polynomial c.

The response z is the sum of the mask and the product cs₁. The hardware already holds the transform of y. Adding it to the transformed product before inversion produces z directly. As the result returns to memory, a bound check examines its coefficients. A successful attempt needs the stored response for output, but the controller can decide whether the response is acceptable without a second scan of that memory.

The next check concerns the residual r₀. Process subtracts cs₂ from w₀, tests the magnitude of the difference and stores it. The next product can proceed while the previous difference is being checked. For a surviving attempt the controller then forms ct₀. During the inverse transform the hint path retrieves the packed high parts. Process checks the correction term, adds it to the residual and determines the hint positions. Only an acceptable response and hint sequence may reach the signature output.

{table:signtime} Signing clocks for three requests accepted on their first attempt
| Controller activity | Level 2 | Level 3 | Level 5 |
| Key, message and mask seed preparation | 1,179 | 1,546 | 2,133 |
| Start attempt, obtain y and transform it | 3,122 | 4,344 | 5,892 |
| Accumulate matrix terms | 1,192 | 2,208 | 4,064 |
| Invert and decompose rows | 1,203 | 1,768 | 2,328 |
| Finish hashing, sample c and transform it | 715 | 723 | 776 |
| Form and check z | 1,464 | 1,830 | 2,562 |
| Form and check r₀ | 1,549 | 2,283 | 3,017 |
| Form ct₀ and generate hints | 1,785 | 2,677 | 3,569 |
| Pack and send the signature | 378 | 507 | 708 |
| Completion boundary | 1 | 1 | 1 |
| Total clocks | 12,588 | 17,887 | 25,050 |

The examples in {ref:signtime} are group 13 case 191, group 3 case 41 and group 5 case 71 respectively. The Level 5 request spends 9,148 clocks on the response, residual and hint calculations together. These checks depend on the challenge and must follow the commitment. Even if all matrix entries were ready at the moment they were needed, the three checks would still represent a substantial portion of the request.

The Level 5 request issued 93 commands to the arithmetic unit. The 15 compact transforms prepare the two small secret vectors. The 16 ordinary forward transforms cover eight low secret polynomials, seven masks and the challenge. Eight matrix rows, seven response polynomials, eight residuals and eight hint corrections account for 31 multiplication commands and 31 inverse transforms. Each matrix command carries seven terms, so a count of commands alone understates the multiplication work.

The eight row inverses provide a direct comparison between arithmetic work and controller time. Each inverse needs 256 issues. The transfer unit spent 2,120 clocks in its computation state across the eight inverses, or 265 per row. Including the memory commands, initial reads, final transfers and completion reports brought the interval to 2,224 clocks, or 278 per row. The separate command launch adds one more clock per row to the controller total.

A failed check discards the candidate signature. The controller allows outstanding transfers to finish before reusing their destinations. Each new attempt selects fresh mask polynomials by advancing the starting index by the length of y. In Level 5 group 5 case 65, the residual check failed on the eighth row. The first attempt had used indices 0 to 6. The second used 7 to 13 and succeeded. The request took 40,730 clocks. A failure in the first response polynomial would have avoided much of the work already spent on the first attempt in this example.

Verification starts with a public key, a signature and a message. The circuit extracts the high parts t₁ from the public key, shifts them left by 13 positions and negates them modulo q. It can transform each polynomial as it becomes available. Performing the sign change at this point lets the arithmetic unit add the challenge product to the accumulated matrix row in the same way as another positive term.

{math} w′ = Az − c(2^{13}t_{1})

The response z comes from the signature. Its transform can proceed while the challenge is being recovered. After inversion, the hint decoder supplies the corrections needed to reconstruct the high parts of w′. The controller packs those parts in row order and hashes them with the message representative. Matching the resulting digest against the challenge in the signature completes the decision, provided that the encoding and magnitude checks also succeeded.

Three Level 5 requests illustrate the effect of early checks. In group 5, case 62 produced a matching digest in 14,945 clocks. Case 61 also reached the digest comparison but returned an invalid decision after 15,154 clocks. Case 64 returned an invalid decision in 2,121 clocks without reaching that comparison. A negative result alone therefore gives little indication of how much arithmetic the verifier performed.

{figure:timeline} Concurrent engine activity for Level 5 key generation and signing

A horizontal interval in {ref:timeline} marks time for which an engine was occupied. The intervals include waits within that engine. During the key generation example, the hash and arithmetic units were occupied together for 9,280 clocks out of 11,785. For the signing example, Process and the arithmetic unit overlapped for 4,393 clocks. Adding the individual activity counts would charge these clocks twice.

{table:activity} Measured engine occupancy in clocks, with overlapping intervals
| Request | Group, case | Hash | Sampler | NTT and transfers | Process | Elapsed |
| KeyGen 2 | 1, 1 | 3,884 | 3,318 | 3,469 | 1,545 | 4,741 |
| KeyGen 3 | 2, 26 | 6,346 | 5,576 | 5,743 | 2,005 | 7,490 |
| KeyGen 5 | 3, 51 | 10,318 | 9,346 | 9,473 | 2,693 | 11,785 |
| Sign 2 | 13, 191 | 5,955 | 4,550 | 11,118 | 3,130 | 12,588 |
| Sign 3 | 3, 41 | 8,438 | 7,407 | 16,070 | 4,456 | 17,887 |
| Sign 5 | 5, 71 | 12,817 | 11,799 | 22,765 | 5,991 | 25,050 |
| Verify 2 | 1, 4 | 5,073 | 2,522 | 5,122 | 1,011 | 7,302 |
| Verify 3 | 3, 34 | 7,634 | 4,863 | 7,687 | 1,279 | 10,075 |
| Verify 5 | 5, 62 | 12,268 | 8,018 | 11,369 | 1,704 | 14,945 |

The number after each operation in {ref:activity} gives the security level. The hash column counts each clock once when either core is busy. The Process count includes hint processing. The arithmetic column counts the time for which the NTT and its transfer unit are occupied, excluding completion reports. For example, the Level 5 key generation trace records 9,193 clocks with the NTT itself busy and 9,473 with transfers included. Of its 22,765 clocks in Level 5 signing, 21,413 were in the computation state. The other 1,352 covered memory commands, initial reads, row transitions and completion of transfers. Even within the computation state, progress depends on operands and available output space.

{table:pauses} Clocks with a blocked transfer during the same key generation and signing requests
| Request | Hash output waiting | Collector space needed | Packet waiting for writer |
| KeyGen 2 | 671 | 583 | 754 |
| KeyGen 3 | 837 | 845 | 615 |
| KeyGen 5 | 617 | 471 | 1,208 |
| Sign 2 | 1,324 | 885 | 1,570 |
| Sign 3 | 1,792 | 1,236 | 2,430 |
| Sign 5 | 2,391 | 1,649 | 3,391 |

The three counts in {ref:pauses} observe different points along the same route. The first records a hash word with no ready receiver. The second records a held input word that could enter the extractor if the collector had sufficient capacity. The third records a completed packet waiting for the writer. When a packet cannot leave the collector, all three conditions can occur together.

The Level 5 signing example illustrates why such counts need a check at the consumer. The writer could not take a packet on 3,391 clocks. Yet at the boundaries between matrix terms, the arithmetic unit spent no clocks waiting for the next polynomial to become ready. It spent 48 clocks with the next term ready while earlier reads finished. The matrix slots had absorbed the uneven delivery rate. A larger collector alone would have no missing term to recover at those boundaries in this request.

## Implementation and performance

### Implementation and measurement

Two questions determine how quickly the accelerator can return a result. How many clock periods elapse between the command and its completion, and how short can each period be on the target device? Simulation gives the first quantity for a particular request and transfer pattern. Timing analysis after placement and routing establishes whether the circuit meets a specified period. A physical run adds the effects of the board interface and its actual clock configuration.

The simulation interval begins on the edge that accepts the command and ends on the edge that accepts completion. The difference between the two edge numbers gives the elapsed clocks. The testbench presents buffered input words as the core becomes ready and accepts the key or signature words without inserting periodic pauses. Input transfers during execution and the last output transfer are included. Preparing the input files and checking the captured bytes on the host are outside the interval.

The full simulation record of 11 December 2026 contains 345 requests drawn from the supported NIST ML-DSA test vectors. For each level it includes 25 key pairs, 60 signatures and 30 verification decisions. The key and signature outputs account for 1,054,960 bytes. Comparison with the expected results confirmed the encoded bytes, the 18 positive and 72 negative decisions and the 70 recorded verification digests. The cycle counts were read from the individual completion records and checked against the case log.

The more detailed activity measurements came from a separate replay of 15 requests in Questa 2024.1. The replay used the same inputs for those requests and reproduced each recorded interval. It also reproduced the 38,056 output bytes and six verification digests in that subset. The replay and the saved full run have different source identifiers. Agreement on these requests supports the use of these examples to explain the schedule. The statistics for all 345 requests remain those of the saved run.

The standalone accelerator was implemented in Vivado 2018.2 for an Artix-7 XC7A200T in the FBG484 package, speed grade 3. Synthesis retiming was disabled. The first routed design missed the 5.880 ns requirement by 0.019 ns. A further physical optimisation pass on the routed design improved the worst setup slack to 0.007 ns. The figures below refer to the saved design after that pass.

{table:timing} Timing checks on the final routed Artix-7 core
| Check | Result | Interpretation |
| Clock period | 5.880 ns | Equivalent to 170.068 MHz |
| Worst setup slack | +0.007 ns | Data arrive before the setup limit |
| Worst hold slack | +0.095 ns | Data remain stable beyond the hold limit |
| Total setup and hold violations | 0.000 ns | No failing endpoints in either check |
| Worst pulse width slack | +1.890 ns | Minimum pulse width requirement met |
| Routed nets | 60,460 of 60,460 | No routing errors reported |

The smallest setup margin in {ref:timing} is seven picoseconds. The limiting path in Process takes 5.429 ns from its source to its destination, including 2.261 ns in logic and 3.168 ns in routing. The remaining timing budget also has to accommodate the clock paths, uncertainty and the receiving register. The reported frequency therefore describes the internal clock requirement met by this implementation. The external data pins were excluded from synchronous input and output timing. A board interface operating at this frequency would require its own timing analysis.

{table:area} Resources attributed to the routed Artix-7 hierarchy
| Hardware included | LUTs | Flip flops | BRAM tiles | DSPs |
| Hash, sampler, writer and decoder | 17,352 | 9,077 | 0.5 | 0 |
| NTT and memory transfers | 7,088 | 2,646 | 6 | 8 |
| Process and its transfers | 7,842 | 3,353 | 0 | 0 |
| Memory banks and routing | 3,860 | 1,737 | 12 | 0 |
| Complete shared datapath | 36,142 | 16,830 | 18.5 | 8 |
| Key generation controller | 2,768 | 1,498 | 0 | 0 |
| Signing controller | 3,778 | 2,750 | 0 | 0 |
| Verification controller | 2,307 | 1,859 | 0 | 0 |
| Complete accelerator | 44,985 | 22,971 | 18.5 | 8 |

The first four rows of {ref:area} are parts of the datapath. The tool reports utilisation at each level of the hierarchy, where some logic can be shared across boundaries. The complete design count comes from the top level. Of the 44,985 lookup tables (LUTs), 43,973 implement logic, 900 store data and 112 implement shift registers. Fifteen 36 Kbit memories and seven 18 Kbit memories account for the 18.5 block RAM (BRAM) tiles.

{table:detail} Selected units within the datapath on Artix-7
| Unit | LUTs | Flip flops | Main use |
| Dual Keccak engine | 11,730 | 3,579 | Two states and their shared control |
| Sampler | 3,083 | 3,235 | Extract, select and group coefficients |
| Sample writer | 683 | 888 | Arrange groups and transfer them to banks |
| Input decoder | 1,416 | 750 | Recover coefficients from encoded objects |
| NTT core | 6,562 | 2,503 | Transform, multiply and accumulate |
| Process arithmetic | 2,257 | 588 | Round, decompose and check coefficients |
| Packer | 1,222 | 186 | Assemble encoded words |
| Hint circuit | 3,168 | 1,543 | Encode positions and recover masks |

The dual hash engine alone uses about 26.1% of all LUTs. The corresponding Level 5 key generation trace in {ref:hash} shows both cores occupied for about 71.5% of the interval. Removing one core would save part of the cost in {ref:detail}, but the work currently performed in parallel would have to share a single state update path. The trace does not establish the change in latency that such a redesign would produce.

The physical implementation used a DE1-SoC board with a Cyclone V 5CSEMA5F31C6 device. A phase locked loop derives the core clock from the 50 MHz board oscillator. The experiment used a nominal 85 MHz clock. The host loads a request through the JTAG interface before the board controller starts the accelerator. A counter in the FPGA measures elapsed core clocks. The controller stores the result locally and transfers it back after completion.

{table:cyclone} DE1-SoC board implementation in Quartus Prime Lite 25.1
| Quantity | Result | Scope |
| Placed logic | 32,070 ALMs | Adaptive logic modules in the fitted board design |
| Registers | 28,454 | Board interface and accelerator |
| Memory and arithmetic | 88 M10Ks, 8 DSPs | Includes the board buffers |
| Clock generation | 1 PLL | Reported core clock of 85.01 MHz |
| Setup and hold slack | +1.806 ns, +0.074 ns | Worst margins over four timing corners |
| Lowest reported Fmax | 100.42 MHz | Internal clock estimate across those corners |

The top level in {ref:cyclone} includes the data buffers and interface needed to operate the board. The frequency estimate applies to the timed clock paths. It does not qualify the external JTAG link at that frequency. An adaptive logic module (ALM) and an Artix lookup table have different structures, so the two logic counts cannot be converted into a percentage area saving.

### Operation performance

At a clock period T in nanoseconds, a request requiring C clocks occupies the core for CT nanoseconds. The reciprocal of the mean time gives the ideal rate for a continuous series of requests with no additional delay between them. For a collection of requests this calculation uses the total elapsed clocks divided by the number of requests. Taking the mean of individual rates would give excessive weight to short requests.

{math} t (µs) = C × T / 1000,      R (operations/s) = 10^{6} / t (µs)

For example, the 25 Level 2 key generation requests required 118,596 clocks. Their mean of 4,743.84 clocks corresponds to 27.894 µs at 5.880 ns per clock. This gives approximately 35,850 key pairs per second before allowing for retirement, the next command or communication with a host.

{table:latency} Simulation clocks and calculated latency and rate at 5.880 ns
| Level | Operation and statistic | Clocks | Time (µs) | Operations/s |
| 2 | Key generation, mean | 4,743.84 | 27.89 | 35,850 |
| 2 | Signing, minimum | 12,561 | 73.86 | 13,539 |
| 2 | Signing, mean | 39,152.88 | 230.22 | 4,344 |
| 2 | Verify, all decisions | 5,723.63 | 33.65 | 29,713 |
| 2 | Verify, valid only | 7,185.67 | 42.25 | 23,668 |
| 3 | Key generation, mean | 7,488.64 | 44.03 | 22,710 |
| 3 | Signing, minimum | 17,846 | 104.93 | 9,530 |
| 3 | Signing, mean | 51,460.32 | 302.59 | 3,305 |
| 3 | Verify, all decisions | 8,051.27 | 47.34 | 21,123 |
| 3 | Verify, valid only | 10,454.17 | 61.47 | 16,268 |
| 5 | Key generation, mean | 11,652.88 | 68.52 | 14,595 |
| 5 | Signing, minimum | 25,002 | 147.01 | 6,802 |
| 5 | Signing, mean | 70,960.00 | 417.24 | 2,397 |
| 5 | Verify, all decisions | 11,668.13 | 68.61 | 14,575 |
| 5 | Verify, valid only | 13,842.50 | 81.39 | 12,286 |

The signing minima in {ref:latency} describe individual requests. Only 15 of the 60 Level 2 requests succeeded on their first attempt. At Levels 3 and 5 the counts were 12 and 7 respectively. Across all 180 signatures, 882 attempts were required. The difference between a minimum and a mean is therefore mainly a question of how often the signing loop repeats and how far it progresses before stopping.

{figure:attempts} Signing clocks and the number of attempts for all 180 signatures

Requests with the same number of attempts occupy different heights in {ref:attempts}. Some attempts end during the response check, while others reach a later residual check. The message length also varies. A single constant cost per retry would overlook both effects. The longest measured signing requests took 147,308, 210,546 and 170,723 clocks at Levels 2, 3 and 5. These are observations from the selected messages and keys. They do not establish an upper bound for signing.

Verification has a different source of variation. Each level contains six valid and 24 invalid signatures. Of the 72 invalid signatures, 52 reached a digest calculation and 20 ended earlier. At Level 5 the six earlier exits averaged only 2,121 clocks, compared with 14,126 clocks for the other 18 invalid signatures. Their presence brings the overall mean below the time normally needed to accept a valid signature.

{figure:verdicts} Mean verification clocks grouped by decision and whether a digest was produced

The separation in {ref:verdicts} matters when estimating the cost of checking signed software. A device receiving mostly authorised updates would usually have to complete the digest comparison. The valid subset in {ref:latency} gives a more relevant indication for that use than the mean of a test collection deliberately containing many invalid inputs.

{table:board} Mean results from the recorded DE1-SoC experiment at nominal 85 MHz
| Level | Operation | FPGA clocks | Core time (µs) | Host time (ms) |
| 2 | Key generation | 4,743.84 | 55.81 | 55.68 |
| 2 | Signing | 41,088.82 | 483.40 | 99.93 |
| 2 | Verification | 5,723.63 | 67.34 | 87.70 |
| 3 | Key generation | 7,488.64 | 88.10 | 59.64 |
| 3 | Signing | 54,085.45 | 636.30 | 104.75 |
| 3 | Verification | 8,051.27 | 94.72 | 111.25 |
| 5 | Key generation | 11,652.88 | 137.09 | 59.78 |
| 5 | Signing | 72,546.70 | 853.49 | 124.15 |
| 5 | Verification | 11,668.13 | 137.27 | 116.42 |

The measurements in {ref:board} use the board record of 9 December 2026. The host interval includes the communication needed for the request and reply. For example, the mean Level 5 signature occupied the core for about 0.85 ms, while the host observed 124.15 ms. At this interface, reducing the arithmetic time alone could remove only a small fraction of the time observed by the host.

Matching the requests by their original identifiers gives identical counts for all 75 key generation and 90 verification requests in the two records. All 180 signing counts differ. The board record totals 11,423,683 clocks and the simulation totals 11,054,817. The difference of 368,866 clocks is confined to signing. Clock frequency changes the duration of a clock, so it cannot explain a difference in the number counted. Establishing the cause requires replaying the same build on both platforms.

### Comparison with published implementations and remaining limits

The software results from Chapter 3 provide two useful points of reference. The reference C implementation gives the cost of following the algorithm on a general purpose processor. The AVX2 implementation uses instructions that operate on several data items at once [20]. A meaningful performance comparison has to consider the clock frequency of each implementation as well as its cycle count.

{table:software} Mean signing cycles and processor frequency for equal execution time
| Level | C cycles | AVX2 cycles | FPGA cycles | C (GHz) | AVX2 (GHz) |
| 2 | 1,355,434 | 333,013 | 39,152.88 | 5.89 | 1.45 |
| 3 | 2,348,703 | 529,106 | 51,460.32 | 7.76 | 1.75 |
| 5 | 2,856,803 | 642,192 | 70,960.00 | 6.85 | 1.54 |

The last two columns in {ref:software} are calculated thresholds. Dividing a software cycle count by the corresponding FPGA time in nanoseconds gives the processor frequency in GHz at which the two times would be equal, assuming a fixed software cycle count. At Level 2 the AVX2 calculation is 333,013 / 230,219 ≈ 1.45 GHz. A processor sustaining a higher rate for this workload could complete the arithmetic sooner.

The embedded implementation gives a different comparison. The Cortex-M4 implementation in pqm4 averages 3,943,121 cycles for ML-DSA-44 signing [23]. This is about 101 processor cycles for each clock used by the FPGA on its Level 2 signing workload. The much greater cycle cost of scalar software helps explain the interest in a dedicated accelerator for an embedded system. These calculations use published workloads, with an earlier version of Dilithium in the desktop study. Establishing an application speedup requires the same algorithm revision, keys, messages and transfer boundary on both systems.

LightHD provides a useful comparison because both designs use four butterfly units, two Keccak cores and eight DSP blocks [17]. The common choice of arithmetic resources raises a more specific question. How much time does each design spend completing an operation once the costs of moving and preparing data are included?

The small secret transform illustrates a difference in where the work takes place. LightHD obtains the first stage results during sampling and rearranges them for the next stage. Here the sampler stores compact signed coefficients. The first stage calculation takes place as the transform reads that representation. This allows the same input path to handle a newly sampled secret in key generation and a decoded secret supplied for signing. It also leaves the original coefficients available for inclusion in the secret key.

{table:units} Resource counts for related functions in LightHD and the combined core
| Function | LightHD LUTs | LightHD FFs | This core LUTs | This core FFs |
| Hash engine | 6,019 | 3,220 | 11,730 | 3,579 |
| Polynomial arithmetic | 2,601 | 2,730 | 6,562 | 2,503 |
| Sampling | 4,035 | 1,157 | 3,083 | 3,235 |
| Process | 2,328 | 2,185 | 7,842 | 3,353 |

The LightHD columns in {ref:units} refer to its key generation and signing architecture [17, Table II]. The present polynomial entry is the NTT core before its transfer unit. The sampler entry excludes the writer and decoder, whereas Process includes its transfer logic and support for verification. The larger register count for sampling and the larger logic count for Process identify where the two implementations differ in resource use. The boundaries do not permit a separate estimate of the cost of adding verification.

{table:resources} FPGA resources and clock frequencies for selected implementations
| Design | FPGA family | MHz | LUTs | FFs | DSPs | BRAM |
| C. Zhao [31] | Zynq 7000 | 96.9 | 29,998 | 10,366 | 10 | 11 |
| Wang, 2 [28] | Zynq 7000 | 159 | 18,558 | 7,342 | 10 | 17 |
| Wang, 3 [28] | Zynq 7000 | 159 | 19,614 | 8,466 | 10 | 21 |
| Wang, 5 [28] | Zynq 7000 | 159 | 20,973 | 9,677 | 10 | 28 |
| Gupta, 5 [32] | Artix-7 | 163 | 13,975 | 6,845 | 4 | 35 |
| Li [33] | Artix-7 | 130 | 32,320 | 9,734 | 24 | 14 |
| H. Zhao [34] | Artix-7 | 119 | 30,304 | 13,559 | 16 | 28 |
| Cui [35] | Artix-7 | 191 | 52,888 | 31,213 | 38 | 11 |
| LightHD [17] | Artix-7 | 212.8 | 20,623 | 13,854 | 8 | 12 |
| This core | Artix-7 | 170.068 | 44,985 | 22,971 | 8 | 18.5 |

The level after a name in {ref:resources} identifies a separate implementation for that parameter set. Wang et al. exclude the Arm processor that prepares and converts data. Gupta et al. implement Level 5. LightHD reports its verifier separately from the signer area. The present implementation selects all three levels and operations at run time. The list also distinguishes Zynq devices from standalone Artix devices.

For a weighted area comparison, Ni et al. assign one equivalent slice to four LUTs or eight flip flops (FFs), 100 to each DSP and 200 to each BRAM tile [17, Table III]. Applying the same weights gives the following estimate.

{math} 44985 / 4 + 22971 / 8 + 8 × 100 + 18.5 × 200 ≈ 18618

This index expresses the resource mix under the chosen weights. It cannot predict how many physical slices the tools will occupy. In particular, using the 10,088 equivalent slices of the LightHD signer to calculate the area overhead of the present verifier would also charge the verifier for differences in hashing, sampling and arithmetic.

{table:compare} Operation costs in thousands of clocks at Levels 2, 3 and 5, in that order
| Design | Key generation | Signing, best | Signing, mean | Verification |
| C. Zhao [31] | 4.2 / 5.9 / 8.8 | 8.4 / 11.4 / 15.8 | 31.6 / 49.5 / 55.3 | 4.4 / 6.2 / 9.0 |
| Wang [28] | 7.8 / 13.0 / 20.2 | 12.2 / 17.5 / 24.3 | 52.0 / 89.2 / 93.7 | 7.7 / 11.2 / 15.9 |
| Gupta [32] | — / — / 63.2 | — / — / 113.9 | — / — / — | — / — / 67.9 |
| Li [33] | 4.4 / 7.3 / 10.9 | 9.8 / 14.8 / 20.2 | 30.1 / 49.5 / 55.2 | 5.0 / 8.0 / 12.7 |
| H. Zhao [34] | 3.9 / 6.5 / 10.9 | — / — / — | 12.8 / 21.4 / 27.6 | 4.2 / 6.9 / 11.5 |
| Cui [35] | 4.8 / 7.9 / 11.8 | — / — / — | 28.8 / 48.6 / 54.7 | 5.2 / 8.5 / 12.5 |
| LightHD [17] | 4.2 / 6.4 / 10.6 | 12.2 / 17.8 / 25.6 | 41.4 / 68.6 / 82.9 | 5.5 / 8.2 / 12.4 |
| This core | 4.7 / 7.5 / 11.7 | 12.6 / 17.8 / 25.0 | 39.2 / 51.5 / 71.0 | 5.7 / 8.1 / 11.7 |

The comparison in {ref:compare} follows the operation order of Ni et al. [17, Table III]. A dash denotes an unavailable entry. The best signing entries for Wang and Li follow the secondary comparison in [17]. For H. Zhao et al. the two signing figures in the original table distinguish reused keys from new keys. Only the latter are shown here [34, Table III]. For C. Zhao et al., the best signing entry uses a prepared key and the mean includes a new key, following the distinction in Chapter 3. The entries for this core use the minimum observed signature time and the full mixture of verification decisions. The studies differ in algorithm revision, message size, key preparation and the selection of signatures. These figures describe the reported workloads.

{table:elapsed} Operation latency in microseconds at the respective clock frequencies
| Design | Key generation | Signing, mean | Verification |
| C. Zhao [31] | 43.1 / 60.4 / 90.5 | 326.1 / 510.8 / 570.9 | 45.6 / 63.8 / 93.3 |
| Wang [28] | 48.8 / 81.6 / 126.9 | 327.3 / 561.1 / 589.4 | 48.3 / 70.6 / 99.8 |
| Gupta [32] | — / — / 387.0 | — / — / — | — / — / 416.0 |
| Li [33] | 33.9 / 56.1 / 83.8 | 231.5 / 380.7 / 424.6 | 38.5 / 61.6 / 97.6 |
| H. Zhao [34] | 33.0 / 54.0 / 91.0 | 108.0 / 180.0 / 232.0 | 36.0 / 58.0 / 97.0 |
| Cui [35] | 25.1 / 41.4 / 61.8 | 150.1 / 254.5 / 286.4 | 27.2 / 44.5 / 65.4 |
| LightHD [17] | 19.7 / 30.1 / 49.8 | 194.5 / 322.4 / 389.3 | 25.8 / 38.5 / 58.3 |
| This core | 27.9 / 44.0 / 68.5 | 230.2 / 302.6 / 417.2 | 33.7 / 47.3 / 68.6 |

The times in {ref:elapsed} retain the same level order. Values for C. Zhao et al. use their integer cycle counts at 96.9 MHz, and the present core uses the unrounded means. The Wang entries use the combined module at 159 MHz [28]. The remaining times follow the respective papers. Published cycle counts rounded to thousands may give slightly different times when divided by the reported frequency.

The strongest result relative to LightHD occurs in Level 3 signing. The mean of 51,460 clocks is about 25.0% below the reported 68,600. At the respective clocks, the difference narrows to 302.6 µs against 322.4 µs, about 6.1%. At Level 5, the mean falls from 82,900 to 70,960 clocks, yet the lower clock frequency of the present design leaves its time about 27.9 µs longer. LightHD also completes key generation faster at every level.

The distinction between the best and mean signing results affects the architectural interpretation. At Level 3 the fastest requests take about 17,800 clocks in both designs. Their mean counts are much further apart. A difference in the number of attempts, the cost of failed attempts or the inputs could all contribute. Isolating the effect of the first stage transform would require a controlled comparison with the same attempt sequence on both implementations.

For Level 5 key generation the present core requires about 11,653 clocks against the 11,800 reported by Cui et al. [35]. The present implementation uses 30 fewer DSP blocks and 7.5 more BRAM tiles. The 191 MHz design still returns the key pair sooner. H. Zhao et al. [34] obtain a larger reduction in signing time with a dedicated circuit for sparse products. The cost of using four general butterfly units throughout the signing calculation is particularly visible after the challenge becomes available.

{table:platform} Separate comparison with the combined ML-DSA-OSH implementation [38]
| Parameter set | Platform | Key clocks | Mean signing clocks | Verify clocks |
| ML-DSA-44 | ZCU102 | 4,872 | 24,283 | 6,637 |
| ML-DSA-44 | This core | 4,743.84 | 39,152.88 | 5,723.63 |
| ML-DSA-65 | ZCU102 | 8,291 | 32,800 | 9,730 |
| ML-DSA-65 | This core | 7,488.64 | 51,460.32 | 8,051.27 |
| ML-DSA-87 | ZCU102 | 14,033 | 37,592 | 14,642 |
| ML-DSA-87 | This core | 11,652.88 | 70,960.00 | 11,668.13 |

ML-DSA-OSH in {ref:platform} targets Zynq UltraScale+ with a 230 MHz constraint, 54,942 LUTs, 29,309 flip flops, 16 DSPs and 29 block RAMs. The present design uses fewer key generation clocks at each level. Signing takes more clocks at every level. The verification comparison is sensitive to the proportion of invalid inputs. For instance, the Level 2 mean of 5,724 clocks rises to 7,186 when restricted to valid signatures, reversing its position relative to the published 6,637.

The mean Level 5 signing result gives a numerical target for further work. At the current period, completing a signature in the 389.3 µs reported for LightHD would allow approximately 66,207 clocks. The present average exceeds this budget by about 4,753 clocks. With an unchanged schedule the alternative would require about 182.3 MHz. These calculations give two ways to state the same performance target.

Three practical limits follow from the measurements. For key generation, the 64 bit SHAKE stream supplies candidates more slowly than the multiplier can consume stored matrix entries. A useful measure across all requests would be the number of clocks for which a missing entry actually delays the multiplier. For signing, the response and residual checks occupy a large part of a successful attempt and recur on retries. A useful comparison would keep the attempt sequence fixed while evaluating a separate path for sparse products. For deployment, the host spends far longer moving data through JTAG than the core spends computing. An interface that transfers complete requests directly from system memory would address a different part of the elapsed time.

The schedule depends on some results becoming available before the operation has finished. This makes the ordering of transfers as important as the arithmetic itself. A matrix slot must remain valid until its last read, a failed attempt must leave no signature bytes at the output, and an early verification decision must still carry the correct request identifier. These conditions provide the starting point for the verification study.

## References

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[17] Z. Ni, A. Khalid, Z. Zhang, Y. Cui, W. Liu, and M. O’Neill, “LightHD: A Lightweight and High-Performance Hardware Accelerator of CRYSTALS-Dilithium,” IEEE Trans. Comput., vol. 75, no. 5, pp. 2007–2019, May 2026. https://doi.org/10.1109/TC.2026.3666457

[20] S. Bai, L. Ducas, E. Kiltz, T. Lepoint, V. Lyubashevsky, P. Schwabe, G. Seiler, and D. Stehlé, “CRYSTALS-Dilithium: Algorithm Specifications and Supporting Documentation,” version 3.1, Feb. 2021. https://pq-crystals.org/dilithium/data/dilithium-specification-round3-20210208.pdf

[23] pqm4 contributors, “pqm4 benchmark results,” Speed Evaluation and Stack Usage, digital signature tables, accessed 14 Dec. 2026. https://github.com/mupq/pqm4/blob/master/benchmarks.md

[28] T. Wang, C. Zhang, P. Cao, and D. Gu, “Efficient Implementation of Dilithium Signature Scheme on FPGA SoC Platform,” IEEE Trans. VLSI Syst., vol. 30, no. 9, pp. 1158–1171, 2022. https://doi.org/10.1109/TVLSI.2022.3179459

[31] C. Zhao, N. Zhang, H. Wang, B. Yang, W. Zhu, Z. Li, M. Zhu, S. Yin, S. Wei, and L. Liu, “A Compact and High-Performance Hardware Architecture for CRYSTALS-Dilithium,” IACR Trans. Cryptogr. Hardw. Embed. Syst., vol. 2022, no. 1, pp. 270–295, 2022. https://doi.org/10.46586/tches.v2022.i1.270-295

[32] N. Gupta, A. Jati, A. Chattopadhyay, and G. Jha, “Lightweight Hardware Accelerator for Post-Quantum Digital Signature CRYSTALS-Dilithium,” IEEE Trans. Circuits Syst. I, vol. 70, no. 8, pp. 3234–3243, 2023. https://doi.org/10.1109/TCSI.2023.3274599

[33] X. Li, J. Lu, D. Liu, A. Li, S. Yang, and T. Huang, “A High Speed Post-Quantum Crypto-Processor for Crystals-Dilithium,” IEEE Trans. Circuits Syst. II, vol. 71, no. 1, pp. 435–439, Jan. 2024. https://doi.org/10.1109/TCSII.2023.3304416

[34] H. Zhao, C. Zhao, W. Zhu, B. Yang, S. Wei, and L. Liu, “Sparse Polynomial Multiplication-Based High-Performance Hardware Implementation for CRYSTALS-Dilithium,” in Proc. IEEE HOST, 2024, pp. 150–159. https://doi.org/10.1109/HOST55342.2024.10545379

[35] Y. Cui, J. Zhong, B. Wang, T. Xu, C. Wang, and W. Liu, “High-Performance Hardware Implementation of Crystals-Dilithium Based on Improved MDC-NTT,” IEEE Trans. Comput., vol. 74, no. 9, pp. 2896–2908, 2025. https://doi.org/10.1109/TC.2025.3576934

[38] Q. Norga, S. Kundu, and I. Verbauwhede, “ML-DSA-OSH: An Efficient, Open-Source Hardware Implementation of ML-DSA (Full Version),” Cryptology ePrint Archive, Report 2025/2337, 2025. https://eprint.iacr.org/2025/2337
