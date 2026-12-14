# Hardware Implementation and Verification

This chapter describes the hardware developed for ML-DSA key generation, signing and verification. The design objective was to reduce the time required for each operation. The main architectural decision was to share the arithmetic, hashing and memory circuits across the three operations and to schedule independent calculations in parallel within each request.

The first part of the chapter explains how data move through the accelerator. It then examines the work performed by each controller, the resources required to implement the design and the performance obtained in simulation and on the development board.

## Design objectives and system architecture

### Operations supported by the core

The caller selects one of the three parameter sets defined in FIPS 204 [2]. Levels 2, 3 and 5 correspond to ML-DSA-44, ML-DSA-65 and ML-DSA-87 respectively. The same circuit supports all three levels. The selection determines the number of polynomials to process, the limits applied to their coefficients and the sizes of the encoded keys and signatures.

{ref:interfaces} gives the information exchanged for a single operation. The level is supplied with every command. A message may also have a context, which identifies its intended use.

{table:interfaces} Inputs and outputs of the three ML-DSA operations
| Operation | Inputs | Outputs |
| Key generation | 256 bit seed and security level | Public key and secret key |
| Signing | Secret key, message, 256 bit randomness and security level | Signature |
| Verification | Public key, signature, message and security level | Validity decision |

The accelerator accepts a complete encoded key each time it signs or verifies a message. This allows consecutive requests to use different keys. It also places the cost of decoding a key and preparing its polynomials inside the measured execution time. An implementation that retains a prepared key between requests has a different timing boundary.

### Organisation of the shared datapath

{ref:system} separates the control of a request from the movement of its data. The upper half shows how the main controller selects one of the three operation controllers. The lower half shows the computational units that all three controllers use. Dashed lines carry control information. Solid lines show the principal transfers and the external command and result paths.

{figure:system} Organisation of the complete accelerator and the connections to shared memory

Only one operation owns the datapath at a time. Within that operation, the selected controller can start a second unit while the first is still working. For example, the sampler can prepare another polynomial from the public matrix while the arithmetic unit multiplies an earlier entry. The coefficient processing unit, called Process in the diagrams, can finish an earlier row while the arithmetic unit starts the next one.

The main controller is a finite state machine. It waits in the idle state until the shared units and all three operation controllers are ready. When a command is accepted, the selected controller captures the input fields that it needs. The main controller retains the operation and the request identifier so that it can route the results back to the caller.

A request to an internal unit specifies a calculation, the input data or their addresses and the destination for the result. The unit acknowledges the request when it can start. It reports completion separately. For example, a sampler can accept the seed for a polynomial long before the last coefficient reaches memory. The arithmetic unit must wait for that polynomial to become available, even though the controller is free to start other work.

### External signals and transfer timing

The external interface uses a clocked handshake. The sender asserts valid when a command or data word is available. The receiver asserts ready when it can accept the transfer. Both signals must be high at the same rising edge. If only valid is high, the sender holds the current word and its accompanying fields until the receiver accepts it.

{ref:ports} lists the ports of the accelerator. The directions are relative to the core. Where a row lists several signals, widths and directions follow the same order. Each output stream has its own ready input, so the caller can pause an output without confusing it with the next one.

{table:ports} External RTL signals and the conditions under which they are used
| Signal names | Direction | Bits | Sampling or transfer condition |
| clk, rst | In, in | 1, 1 | Rising edge clock and active high reset |
| start_valid_i, start_ready_o | In, out | 1, 1 | Both high accept one command |
| start_op_i, start_param_i | In, in | 2, 2 | Operation and parameter codes at command acceptance |
| start_id_i | In | 16 | Identifier captured with the command |
| start_seed_i, start_rnd_i | In, in | 256, 256 | Seed for key generation or randomness for signing, sampled with the command |
| start_message_len_i, start_context_len_i | In, in | 16, 9 | Byte lengths for signing or verification |
| start_internal_message_i | In | 1 | Selects an already formatted message when high |
| start_signature_len_i | In | 16 | Signature byte length for verification |
| key_valid_o, key_ready_i | Out, in | 1, 1 | Both high transfer one key word |
| key_data_o, key_bytes_o, key_type_o | Out | 64, 4, 1 | Data, valid byte count and key type. Zero selects the public key |
| key_index_o, key_last_o, key_id_o | Out | 10, 1, 16 | Index, end of this key and request identifier on a key transfer |
| sign_input_valid_i, sign_input_ready_o | In, out | 1, 1 | Both high transfer one signing input word |
| sign_input_data_i, sign_input_bytes_i, sign_input_index_i, sign_input_last_i | In | 64, 4, 16, 1 | Word, byte count, frame index and last word flag on the signing input |
| signature_valid_o, signature_ready_i | Out, in | 1, 1 | Both high transfer one signature word |
| signature_data_o, signature_bytes_o, signature_index_o, signature_last_o, signature_id_o | Out | 64, 4, 10, 1, 16 | Word, byte count, index, final word flag and request identifier on a signature transfer |
| verify_input_valid_i, verify_input_ready_o | In, out | 1, 1 | Both high transfer one verification input word |
| verify_input_data_i, verify_input_bytes_i, verify_input_index_i, verify_input_last_i | In | 64, 4, 16, 1 | Word, byte count, frame index and last word flag on the verification input |
| done_valid_o, done_ready_i | Out, in | 1, 1 | Both high accept the completion record |
| done_code_o, done_id_o, done_stage_o, done_detail_o | Out | 3, 16, 3, 3 | Status, identifier, stage and detail at completion |
| verify_accept_o | Out | 1 | Read with successful verification completion |
| sign_attempts_o, sign_rejections_o, sign_next_nonce_o | Out | 17 each | At signing completion, attempts, rejections and next mask index |
| busy_o, fault_o | Out, out | 1, 1 | Continuous status for activity and fatal fault |

The operation codes 0, 1 and 2 select key generation, signing and verification. The parameter codes 0, 1 and 2 select Levels 2, 3 and 5. A signing request sends the secret key first and the message data second. Verification sends the public key, the signature and then the message data. Each input object is a separate frame. The index starts at zero again for each frame.

A 64 bit transfer can carry up to eight bytes. A byte count indicates how many bytes belong to the object, and the word index and final marker identify its position. This matters at the end of a signature. An ML-DSA-65 signature occupies 3,309 bytes, so 413 complete words carry the first 3,304 bytes and five bytes of the next word complete the signature. Including the unused three bytes would change its encoded length.

The identifier in {ref:ports} belongs to the external request. The controller also tracks the smaller tasks that it issues internally. For example, the two hash cores can finish sampling jobs in a different order from their launch order. A returned identifier selects the outstanding task whose destination may now be released to the next consumer.

### Completion and recovery

The top controller checks that the completing operation has the expected identifier and that the shared hardware is idle. It presents the result until the receiver accepts it. A short retirement phase then returns ownership to the idle state. The interval to acceptance of the result and the interval between consecutive accepted commands are consequently different measurements.

Three outcomes are important for the caller. A correctly processed verification request can return a negative decision. An invalid command, such as a reserved parameter code, produces an error report. A failure of internal ownership, such as a completion with the wrong job identifier, prevents further normal transfers and requires reset. Keeping these outcomes distinct prevents an internal failure from being interpreted as an ordinary invalid signature.

## Shared computational units

The shared datapath contains four main computational units. Keccak generates the byte sequences required by the algorithm. The sampler converts selected sequences into polynomials. The number theoretic transform (NTT) unit handles polynomial products, and Process separates, checks and encodes the results. Each unit has its own control logic, which allows the units to operate on different polynomials at the same time.

### Keccak and the dual hash engine

ML-DSA uses the same hash construction in two ways. When the controller needs a digest, it requests a specified number of bytes. When it needs a polynomial, the sampler may have to discard some of the generated values and ask for more. Both uses rely on SHAKE, a function that can continue producing bytes from the same input.

The public matrix illustrates the benefit of having two Keccak cores. Each matrix entry uses the same public seed with a different row and column index. Since one entry does not depend on the value of another, the second core can work on a new entry while the first is still producing bytes. {ref:keccakpath} shows the two independent states, the common input dispatcher and the point at which the output streams meet.

{figure:keccakpath} Assignment of independent SHAKE requests and separation of the output paths

Each core in {ref:keccakpath} holds a 1,600 bit state arranged as 25 lanes of 64 bits. Incoming bytes are combined with the portion of the state used for input and output. At the end of a message the core inserts the suffix and padding required by SHAKE. A permutation updates the entire state before output begins [5].

A lane is one 64 bit word of the state. The two coordinates of a lane identify its column and row, both numbered from zero to four. During a permutation the circuit reads all 25 lanes together. {ref:roundlogic} follows the calculation from one rising clock edge to the next. The five steps between them form one round [5].

{figure:roundlogic} Datapath for one Keccak round within either hash core

The first step, θ (theta), combines the five lanes of each column by exclusive OR (XOR). Each bit of this result records whether an odd number of the five input bits are set. For a column x, the circuit takes the result from the column on its left and combines it with the result from the column on its right, rotated left by one bit. The resulting correction D[x] is the same for all five lanes in column x. Each lane receives the correction by XOR.

Two changes of position follow. The ρ (rho) step rotates the bits within a lane. The π (pi) step moves the whole lane to another position. For example, the lane at (1, 0) rotates left by one bit and moves to (0, 2). Both the rotation and the destination are fixed, so the hardware connects each bit directly to its destination. No variable shift distance has to be calculated during a round.

The χ (chi) step combines three lanes of the rearranged state B. For each bit in a lane, the circuit inspects the same bit in the next two lanes of its row. It flips the original bit only when the first neighbour holds zero and the second holds one. At the end of a row the selection wraps back to the beginning. All lanes use the values present before this step, so the updates can take place together.

Finally, ι (iota) applies a constant selected by the round index to lane (0, 0). Only seven bit positions can change in this step. The lookup therefore stores seven bits for each round. The next rising edge captures the updated state. The same circuit executes rounds 0 to 23 in 24 clocks. This reuse keeps the round hardware compact, while the delay through θ, χ and ι and the wiring between them must fit within one clock period.

The amount of data that can be taken from the state between permutations is called the rate. {ref:rateshw} relates that rate to the number of 64 bit transfers at the output. Each word transfer occupies at least one clock. A permutation updates the state before the next block becomes available.

{table:rateshw} Work for one full output block with a 64 bit transfer path
| Function | Bytes per block | Words per block | Permutation clocks | Typical use in this core |
| SHAKE128 | 168 | 21 | 24 | Public matrix |
| SHAKE256 | 136 | 17 | 24 | Secrets, masks, challenges and digests |

The block lengths in {ref:rateshw} follow from the SHAKE rates [5]. A matrix polynomial needs at least 768 bytes to form 256 candidates of three bytes each. Four SHAKE128 blocks supply only 672 bytes. A fifth block is therefore necessary even if every candidate is accepted. The sampler can stop as soon as it obtains the last coefficient, so the fifth block need not be consumed in full.

A complete matrix calculation therefore lasts considerably longer than a single permutation. Even with no rejected candidates, its five output blocks require five permutations, or 120 round updates. The same core also has to absorb its seed and supply the requested words. The second core can supply data to the output interface during some of these updates.

One input stream supplies the two cores. The dispatcher prefers the next core in turn and can use the other if the preferred one is occupied. A spacing counter enforces a minimum separation of 26 clocks between launches. The preceding input must also have finished. The interval is therefore a lower bound on launch spacing. It is independent of the 24 rounds required by a permutation.

The output arbiter decides which core may transfer the next 64 bit word. When both cores can proceed, it alternates priority. If the sampler has no room for the selected word, it deasserts ready. This is backpressure. The arbiter retains its selection until the transfer takes place so that the offered data and the job identifier remain unchanged.

Sampled data travel through two holding slots. If both are occupied by different streams and the older word cannot move, the other word can advance when its own context has room. A word cannot pass an earlier word of the same stream. This rule allows one calculation to continue while the other is waiting for storage.

A digest uses a different return path. The adapter holds the first 64 bit word from a core and pairs it with the next word from that core. It reports the number of valid bytes when the result ends. This is the origin of the 128 bit internal digest interface. The underlying Keccak output and the sampler input each carry 64 bits per transfer.

To measure how often the design uses both states, the simulation recorded a busy indication for each core on every clock. {ref:hash} separates the intervals in which one, both or neither core was occupied. The case numbers identify the original NIST inputs.

{table:hash} Keccak activity during three key generation requests, in clocks
| Level and case | Only core 0 | Only core 1 | Both cores | Neither core | Total interval |
| 2, group 1 case 1 | 205 | 684 | 2,995 | 856 | 4,741 |
| 3, group 2 case 26 | 279 | 1,031 | 5,036 | 1,143 | 7,490 |
| 5, group 3 case 51 | 1,397 | 498 | 8,423 | 1,466 | 11,785 |

The activity counters in {ref:hash} sample the clocks strictly between the accepted start and completion edges. Each row therefore accounts for one clock fewer than the total interval. In the Level 5 trace both cores were busy for 8,423 clocks. At least one was busy for 10,318 clocks. These counts include absorption, permutation, output and time waiting for a receiver. They measure concurrent use of the cores and do not imply that two words left the arbiter on each clock.

### Sampling and coefficient delivery

A SHAKE result is a sequence of bytes. The calculation that requested it determines how those bytes become coefficients. The matrix requires values distributed over the full modulus. The secret vectors need small signed values, and the mask requires wider signed values. A challenge instead requires a specified number of nonzero positions with signs. The hardware shares the input and output paths while preserving the different acceptance rules [2].

For a matrix entry, the first difficulty is the difference between the input and output widths. Keccak produces eight bytes per transfer, but a matrix candidate occupies three bytes. The sampler has to keep unused bytes across transfers. {ref:sampling} follows eight candidates, labelled A to H, through three input words and into the two coefficient buffers.

{figure:sampling} Byte alignment, rejection and collection of public matrix coefficients

Candidate C illustrates the alignment problem. Its first two bytes, C0 and C1, occupy the last two positions of word 0. Its third byte, C2, arrives at the start of word 1. The extractor joins these bytes, keeps the lower 23 bits and tests the result against the modulus q = 8,380,417. A candidate of 8,380,416 is accepted, whereas 8,380,417 is discarded. The compaction circuit closes the gap left by a discarded value while keeping the remaining candidates in order.

To allow the two Keccak cores to take turns, the circuit retains a separate partial field, coefficient count and destination for each core. The two contexts in {ref:sampling} each have room for 32 coefficients. The sampler reserves space for values already in the pipeline. Without that reservation, earlier results could occupy the last free positions before a newly admitted group arrives.

This repeating pattern of two, three and three candidates gives eight candidates every three accepted input words. A polynomial therefore needs at least 96 such words. A pointwise multiplication consumes the same polynomial in 64 groups of four coefficients. Even an uninterrupted stream of acceptable candidates cannot supply a new polynomial every 64 clocks on this interface. The schedule must use time during other calculations to build up a supply of matrix entries.

The same 64 bit input has a different interpretation for the secret, mask and challenge polynomials. {ref:samples} shows how each rule affects the number and format of the words that reach the memory banks.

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

The elapsed time for a sampling job includes the supply of input words and the transfer of its output. {ref:jobs} groups the jobs observed during a diagnostic replay of three key generation, six signing and six verification requests. Several jobs can belong to one request.

{table:jobs} Sampler job duration in the 15 case diagnostic, in clocks
| Kind | Jobs | Minimum | Median | Maximum |
| Matrix | 510 | 237 | 249 | 1,919 |
| Secret | 34 | 155 | 184 | 411 |
| Mask | 32 | 316 | 341 | 1,952 |
| Challenge | 12 | 298 | 342.5 | 394 |

Each interval in {ref:jobs} begins when the sampler accepts a job and ends when the receiver accepts its status. It includes time waiting for bytes and for space downstream. It can therefore include delays in the writer and does not measure the extractor in isolation. The long intervals for individual matrix and mask jobs cannot be assigned to rejection sampling alone. Mask extraction uses fixed width fields, yet its longest observed interval also exceeded 1,900 clocks.

### Number theoretic transform and polynomial multiplication

A direct polynomial product requires contributions from many pairs of coefficients. The NTT changes the representation so that multiplication can proceed one position at a time. The inverse transform then recovers coefficients in their original order. The public matrix is already generated in the representation required for multiplication. A vector such as the signing mask must first pass through the forward transform.

The arithmetic engine has to perform two quite different tasks. During a transform it combines coefficients separated by a distance that changes at each stage. During multiplication it combines coefficients at corresponding positions in two polynomials. The design uses the same four butterfly units for both tasks. Most of the difference lies in the way the operands reach them and the order in which their results return to memory.

A butterfly is the arithmetic circuit that takes two values and combines them using a stage dependent constant called a twiddle factor. {ref:nttpath} follows the first eight operands from memory through four butterflies. The return path supplies intermediate values to later stages.

{figure:nttpath} Four butterfly units with shared operand selection and result ordering

An issue is the event at which the arithmetic pipeline accepts its next group of operands. A forward transform begins with two words separated by 32 word addresses. The first pair contains coefficients 0 to 3 and 128 to 131. Each of the four butterfly units therefore receives a pair separated by 128 positions. The next two words supply the next four pairs. After 32 issues the circuit has processed all 128 pairs of the first stage.

The next stage needs a different pairing. Writing every intermediate polynomial to the shared banks would make other units wait for those same ports. Instead, the transform keeps the intermediate words in three first in, first out queues with capacities of 32, 32 and 16 words. The stage and issue counters determine which lanes are paired, which queue receives each word and which roots of unity are read from the twiddle table. Only the first input and the final result have to cross the shared bank interface for an ordinary transform.

The organisation in {ref:nttpath} draws on the four butterfly schedule described by Ni et al. [17]. The queue controls, bank transfers and handling of delayed results were implemented for this datapath. A tag moves alongside the arithmetic and retains the destination and ordering of the issued pair. By the time that pair returns, the issue counter may already describe another stage.

### Modular arithmetic in the butterfly

Each butterfly computes two results from the same inputs. In {ref:bfcalc}, a and b are two input coefficients, ζ is the twiddle factor and q is the modulus. The upper path forms a product and adds it to a. The lower path delays twice the value of a until the upper result is available.

{figure:bfcalc} Product reuse and timing alignment in a forward butterfly

Let u denote the first result and v the second. The two operations performed by the circuit are

{math} u = (a + bζ) mod q,     v = (2a − u) mod q

Substituting a + bζ for u gives v = a − bζ modulo q. The second path therefore needs only a delayed copy of 2a and a modular subtraction.

For example, a = 7, b = 2 and the first twiddle ζ = 4,808,194 give a sum of 9,616,395. Subtracting q leaves u = 1,235,978. The lower path forms 14 − 1,235,978 and adds q to the negative difference, giving v = 7,144,453. Both outputs now lie in the interval from zero to q − 1.

For the inverse butterfly the product uses the difference of the inputs, while the companion path forms their sum. Each output is divided by two in modular arithmetic. For an even residue the circuit shifts right once. For an odd residue it adds the odd modulus before shifting, which preserves the residue and makes the numerator even. Eight inverse stages apply a total scale of 1/256. The final scaling step described in Chapter 2 is thus distributed across the stages.

The hardware must also reduce the wide product to a 23 bit residue. The identity q = 2²³ − 2¹³ + 1 gives 2²³ ≡ 8191 modulo q. It therefore permits a contribution in the upper bits of a product to be replaced by a smaller combination of shifts and additions. For an intermediate value P, let d be its lowest 23 bits, l the next ten bits, h the following 13 bits and t the remaining upper bits.

{math} P = d + 2^{23}(l + 2^{10}h) + 2^{46}t

{math} P ≡ d + 8191l + 7167h + 49145t   (mod q)

The constants 8191, 7167 and 49145 are the residues of 2²³, 2³³ and 2⁴⁶ respectively. For example, multiplying l by 8191 requires a shift by 13 places followed by subtraction of l. The circuit registers the partial sums before combining them and reduces the remaining upper bits once more. A final conditional subtraction places the result in range. On the Artix-7 device each butterfly uses two digital signal processing (DSP) blocks for the product path.

### Transform scheduling and accumulation

The first forward stage has a useful special case. The small secrets contain only values from −4 to 4 across the supported parameter sets. The first twiddle is fixed at 4,808,194. The product for each possible secret coefficient can therefore be selected from nine known residues. The compact input path combines that product with the other operand and places the sum and difference in the order needed for stage two.

The number of times the arithmetic pipeline accepts a group of operands gives a useful measure of its work. {ref:issues} compares those counts for a full transform, a transform that takes advantage of small secrets and an operation that works on corresponding positions.

{table:issues} Arithmetic issue counts for one polynomial with no stalls
| Operation | Work per issue | Issues | Additional work outside the issue count |
| Forward NTT | Four butterflies | 256 | First reads, pipeline drain and result transfers |
| Inverse NTT | Four butterflies | 256 | Final writes and retirement, with scaling inside the stages |
| Small secret transform | Four butterflies after the lookup | 224 | Compact input, first stage arithmetic and pipeline drain |
| Pointwise product | Four products | 64 | Operand alignment, optional accumulation and completion |

The difference of 32 issues in {ref:issues} applies to one eligible secret. Seven first vector secrets in Level 5 key generation avoid 224 ordinary butterfly issue clocks in total. This is a count of work moved into the compact input path. It would overstate the benefit to subtract all 224 clocks from the end to end time without accounting for the input schedule and other work running alongside it.

The transfer unit also accepts a whole matrix row as one command. The first term starts the sum. Each later term reads the existing sum and adds its product before writing the updated word. The unit retains the accumulator destination for the row, but releases a matrix slot when the final input word of that term enters the engine. It waits at a term boundary if the next polynomial is unavailable or the previous reads have yet to retire.

### Coefficient processing, packing and hints

The inverse transform produces coefficients, but the next step rarely uses a complete coefficient unchanged. A public key needs the high part of a value, signing needs both parts, and a verifier uses hints to correct the high part. Process performs these calculations on four coefficients at a time, matching the width of one memory word.

{ref:processing} shows the key generation path. The four inputs at the top belong to one inverse row. A second read supplies the four corresponding secret coefficients. Adding the two groups and separating the result in the same pass avoids writing an intermediate sum to memory.

{figure:processing} Addition, rounding and the two storage formats produced during key generation

Four lanes accept four coefficients per transfer. A group carries an operation tag and parameter selection through four registered stages. When the following unit cannot accept a result, the stored data and their control information remain associated. At full input rate a polynomial occupies 64 accepted groups. Extra clocks arise from obtaining operands, filling and emptying the pipeline and returning the results.

The selected operation determines the use of each stage. For addition and subtraction the first stage forms a provisional result and the next corrects it modulo q. For rounding, the corrected value is divided into high and low fields. The remaining stages carry these fields and any decision flags to the output. {ref:process} identifies which calculations can share the same pass through these stages.

{table:process} Operations combined within a single pass through Process
| Operation | Work performed on one group | Destination or decision |
| Key generation | Add the second secret and apply Power2Round | Store low parts and pack the public high parts |
| Signing commitment | Separate each coefficient into high and low parts | Store the low parts and pack the high parts for hashing |
| Signing residual | Subtract the challenge product and check the bound | Retain the difference or reject this attempt |
| Signing hints | Check the correction term, add it and form hint bits | Supply positions to the hint encoder |
| Verification | Apply the decoded hint while extracting high parts | Pack the reconstructed commitment |

For key generation the quantity t is the result of adding the second secret to a coefficient of the inverse row. Power2Round represents it as a multiple of 8192 plus a small signed remainder. The high part t₁ counts multiples of 8192 and the low part t₀ contains the remainder.

{math} t = 8192t_{1} + t_{0}

For t = 20,000 the result is t₁ = 2 and t₀ = 3,616. The public key receives only the ten bit field for t₁. The packer collects four such fields per group and sends a word whenever it has accumulated 64 bits. Each row therefore produces 256 × 10 / 64 = 40 words. The low part remains in polynomial memory for the secret key.

The decomposition used during signing has a different interval at Level 2. The interval is 190,464 at Level 2 and 523,776 at Levels 3 and 5. Both constants have useful binary forms. The first equals 93 times 2¹¹, and the second equals 2¹⁹ − 2⁹. The circuit estimates the high part with fixed shifts and additions, forms the corresponding multiple and subtracts it from the original coefficient. It then corrects the residual at the wrap around the modulus.

The high part has 44 possible values at Level 2 and 16 at the other levels. Each Level 2 row consequently needs 24 words of 64 bits, whereas each Level 3 or Level 5 row needs 16. Four rows of 24 words and six rows of 16 words both occupy 96 words. This explains why different parameter sets can require the same amount of storage for the encoded commitment.

A hint tells the verifier whether the high part needs a correction. The signing circuit inspects four hint bits together. Each set bit is assigned an output position by counting the set bits in earlier lanes and adding the number already emitted. If only lanes zero and three are set, their indices occupy two adjacent bytes even though their coefficients are three positions apart. The encoder records a cumulative count after each row.

On verification, the decoder checks the row counts, the order of the positions and the unused bytes. It reconstructs the masks that accompany successive groups. Process then increments or decrements the high part where a hint is present, using the sign of the low part to select the direction. The correction wraps over 44 or 16 values as appropriate. This places the reconstructed high parts directly on the packing path used to form the verification digest.

## Memory organisation and operation scheduling

### Polynomial storage and address map

The main memory has to deliver two operands to a multiplication while accepting results from other units. Dividing the memory into banks allows independent accesses to proceed together. The controller places values that are needed at the same time in different banks wherever possible. It can also reuse an address after the last read of its previous contents.

The coefficient store contains four logical banks. Each bank holds 1,024 words of 92 bits, and each word holds four 23 bit residues. The memory therefore provides 64 full polynomial slots. Compact secrets and encoded fields use the lower 64 bits of the same words. The logical capacity excludes the queues, twiddle storage, local challenge memory and any unused bits in the underlying FPGA memory blocks.

{math} 4 × 1024 × 92 = 376832 bits = 47104 bytes

At Level 5 the public matrix alone would require 56 of the 64 slots if stored in full. Only eight would remain for both operands, transformed secrets, the running sum and intermediate results. The controller therefore produces the matrix in order and reuses a circular set of slots. A slot passes through three conditions. It is reserved before generation starts, becomes ready when the writer reports completion and becomes free after its last word has been consumed.

{ref:memmap} shows the allocation for the largest parameter set. Each column represents one bank. The address at the left is the first word of a slot. A dark strip occupies one quarter of a slot because a compact secret uses only 16 words. White space is outside the indicated allocation for this operation.

{figure:memmap} Level 5 key generation memory map in units of 92 bit words

The first matrix product reads a transformed secret in bank 2 and a matrix entry in bank 3. It writes the sum to bank 1. Once the row is complete, its inverse goes to the last slot of bank 0. This arrangement leaves the two source banks available for the next row. {ref:map} gives the address calculation for each group of values.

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

Signing and verification use the same banks differently. {ref:reuse} lists the first address of each allocation and the data that replace it. A transformed polynomial occupies the same number of full words as its original coefficient vector.

{table:reuse} Reuse of the four banks in signing and verification
| Bank | Signing | Verification |
| 0 | First secret then mask at 0 to 447. Low commitment rows replace consumed masks. Second secret at 448 to 959. Scratch at 960. | Shifted and negated public rows at 448 to 959. Challenge and inverse scratch at 960. |
| 1 | Accumulator at 0, low secret rows from 64. The eighth low commitment row reuses address 0 after the final accumulation. | Accumulator at 0, decoded hints from 64 and packed reconstructed rows from 576. |
| 2 | Transformed first secret at 0, transformed mask at 448 and packed high parts at 896. Products later reuse words 448 to 575. | Response vector from 0, with its transform in place. Transformed challenge at 896. |
| 3 | Matrix ring, then response at 0, transformed challenge at 448 and residual rows at 512. | Matrix ring released one term at a time. |

The signing and verification schedules in {ref:reuse} allow nine matrix slots at Levels 2 and 3 and sixteen at Level 5. During signing, storing a low commitment row over a mask is safe because the transformed mask remains in bank 2. The response can therefore be formed later without reading the original mask again. At Level 5 there are eight rows but only seven mask slots. The last row uses the space released by the accumulator.

The most extensive reuse takes place in bank 3. {ref:banklife} shows the change during Level 5 signing. At the top, the numbers identify slots. At the bottom, they are word addresses. The symbol ĉ denotes the transformed challenge.

{figure:banklife} Reallocation of the matrix bank after the last term of a signing attempt

The distinction between a logical address and its lifetime also explains how the design accommodates a large change in working data after the challenge is known. Bank 3 initially supplies the matrix. Once the last term has been consumed, the same 1,024 words can hold seven response polynomials, one transformed challenge and eight residual polynomials. These occupy exactly 448 + 64 + 512 words.

### Memory arbitration and conflicting requests

Two ports permit two accesses in a clock only when the accesses are compatible. A simultaneous read and write of the same address needs a well defined order. {ref:bankport} shows the two decisions required for a transfer. The router first decides which client may use a port. Each bank then checks the pending requests on its two ports.

{figure:bankport} Admission, ordering and readback for one dual port bank

The NTT and the sampler writer each have a connection to the router. Process shares a third connection with direct transfers requested by the operation controller. A command specifies which bank ports it needs together. Among commands whose ports are available, the router rotates priority so that the same client does not always win. Each granted port retains the identity of its owner until the transfer finishes. This directs returning data to the unit that requested them.

Within each bank, port A and port B each have a queue of two requests. Suppose port A has an older write to word 40 and port B requests a read from word 40. Allowing the read to bypass the write would return a value from the previous use of that slot. The age comparison holds the read until the write can proceed. A read of an unrelated address can proceed independently. For simultaneous arrivals the ordering rule places A before B.

A registered read response and one extra holding position per port absorb a brief pause by the consumer. The queue compares addresses, validity and access type while the 92 bit data remain in separate storage. This limits the amount of information that must pass through the collision checks.

### Key generation controller

Key generation has two outputs with different dependencies. The public key begins with the public seed, which is available almost immediately. The secret key contains a digest of the entire public key, so it cannot be completed until the public rows have been packed and hashed. The controller exploits this difference by transmitting available public words while it computes the remaining rows.

Key generation begins by expanding the 32 byte input seed together with the dimensions of the selected matrix. This produces the public seed ρ, the seed for sampling the secrets and the secret value K. The first four words of the public key carry ρ. The controller can offer them to the caller while it schedules sampling for the two secret vectors and the matrix.

In the Level 5 trace for group 3, case 51, the first word of ρ transferred 55 clocks after command acceptance. The last secret key word transferred at clock 11,781. The short delay to the first word reflects seed expansion. The complete request also includes 56 matrix products and the processing of eight rows.

The first secret vector, s₁, is needed in every matrix row. Each completed polynomial can enter the compact transform path independently. The second vector, s₂, is different. Its first polynomial is needed only after the first row has returned from the inverse transform. The producer can therefore give matrix entries a lead while reserving time to generate each second secret before its row needs it.

Consider the first row at Level 5. Seven matrix entries meet seven transformed secrets in succession. The arithmetic unit accumulates their products in bank 1. The inverse transform places the row in bank 0, where Process can add the corresponding s₂ polynomial and separate the result into high and low parts. The accumulator is now available to begin the next row. The next inverse must wait until Process has finished with the previous contents of its destination.

{ref:keyflow} shows the three activities that proceed together after expansion. The centre follows the arithmetic unit. A dashed arrow marks a result that another unit needs before it can proceed. The two circles marked S connect the second secret polynomial on the left to the addition for the same row on the right.

{figure:keyflow} Key generation from seed expansion to the completion handshake

The packed high parts form the remainder of the public key. The output circuit can queue up to eight packed words at a time and forward them while preserving the complete row in bank 1. If the receiver pauses long enough to fill this queue, the controller can recover the unsent words from memory using the count already transferred.

The hash of the public key must cover exactly the seed and all the packed rows in order. The controller can start hashing the first 100 words during the final inverse transform if the earlier row processing and sampling jobs have finished, the inverse has released its source and the caller has accepted those words. These 100 words comprise the seed and 96 words from the packed rows. If the conditions are not met, the circuit reads the complete packed part from memory instead. The resulting digest, tr, must be available before the secret key can be completed. The secret key contains ρ, K, tr, the two secret vectors and the low parts of the rows [2].

To separate the cost of matrix arithmetic from the cost of completing the keys, {ref:keytime} groups the main controller states by the work they supervise. The three inputs are the same as those used for the Keccak activity measurements in {ref:hash}.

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

### Signing controller

A signing request can require several attempts before the coefficients satisfy the bounds in ML-DSA [2]. The key and message remain the same throughout. The mask must change on each attempt. {ref:signflow} separates work performed once per request from work repeated after an unsuccessful attempt.

{figure:signflow} Signing sequence and the return path after a failed bound or hint check

Signing starts with an encoded secret key. As the decoder completes a polynomial, the transform unit can begin preparing it while the input circuit receives later parts of the key. The small secret vectors use the compact first stage. The larger low parts, t₀, use the ordinary transform. These transformed secrets are retained for the whole request. A second attempt to sign the same message therefore avoids decoding and transforming the key again.

The controller combines tr with the formatted message to obtain the message representative μ. It then combines K, the supplied randomness and μ to derive the seed for the mask vector y. At Level 5, available matrix storage allows the producer to begin preparing the first row while this work is in progress. The mask depends on the signing attempt, whereas the matrix depends only on ρ. The controller regenerates matrix entries on a retry because the earlier entries have given up their space to the response and residuals.

The product Ay is the commitment used to form a challenge. Its high coefficients determine what the verifier must reconstruct. The low coefficients are needed later to check whether the candidate signature can be released.

For each completed row of the product Ay, Process stores the low part w₀ and packs the high part w₁. The packed rows have two uses. They enter the hash with μ to form the challenge, and they provide the high parts needed to generate hints later. Once matrix sampling has released the hash path, the controller can supply completed rows in order without waiting for all outstanding row processing to finish. The challenge sampler then turns the digest into a sparse polynomial c.

The resulting challenge has relatively few nonzero coefficients. Multiplication by c still uses the common arithmetic unit. The controller first calculates the response, then checks a residual, and finally determines whether the correction can be represented within the permitted number of hints.

The response z is the sum of the mask and the product cs₁. The hardware already holds the transform of y. Adding it to the transformed product before inversion produces z directly. As the result returns to memory, a bound check examines its coefficients. A successful attempt needs the stored response for output, but the controller can decide whether the response is acceptable without a second scan of that memory.

The next check concerns the residual r₀. Process subtracts cs₂ from w₀, tests the magnitude of the difference and stores it. The next product can proceed while the previous difference is being checked. For a surviving attempt the controller then forms ct₀. During the inverse transform the hint path retrieves the packed high parts. Process checks the correction term, adds it to the residual and determines the hint positions. Only an acceptable response and hint sequence may reach the signature output.

A failed check discards the candidate signature. The controller allows outstanding transfers to finish before reusing their destinations. Each new attempt selects fresh mask polynomials by advancing the starting index by the length of y. In Level 5 group 5 case 65, the residual check failed on the eighth row. The first attempt had used indices 0 to 6. The second used 7 to 13 and succeeded. The request took 40,730 clocks. A failure in the first response polynomial would have avoided much of the work already spent on the first attempt in this example.

The cost of a successful attempt can be examined without the variation introduced by retries. {ref:signtime} uses three examples in which every check passed on the first attempt.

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

### Verification controller

The verifier has to reconstruct the value used to form the signing challenge. It receives the public key, a proposed signature and the message. Its first checks concern the form of these inputs. An incorrectly encoded hint or an out of range response can end verification before the final digest is calculated. A failure to transfer the requested data is reported separately as an interface error.

Verification starts with a public key, a signature and a message. The circuit extracts the high parts t₁ from the public key, shifts them left by 13 positions and negates them modulo q. It can transform each polynomial as it becomes available. Performing the sign change at this point lets the arithmetic unit add the challenge product to the accumulated matrix row in the same way as another positive term.

Let A denote the matrix generated from the public seed, z the response in the signature, c the recovered challenge and t₁ the public coefficients. The shift by 13 restores the scale of t₁ used before rounding. The verifier calculates the polynomial vector w′ as follows.

{math} w′ = Az − c(2^{13}t_{1})

The negative term is prepared when t₁ enters the core. For example, a public coefficient of 2 becomes −16,384, represented by the residue 8,364,033. This allows the row accumulator to use its existing addition path when the challenge product becomes available.

The response z comes from the signature. Its transform can proceed while the challenge is being recovered. After inversion, the hint decoder supplies the corrections needed to reconstruct the high parts of w′. The controller packs those parts in row order and hashes them with the message representative. Matching the resulting digest against the challenge in the signature completes the decision, provided that the encoding and magnitude checks also succeeded.

{ref:verifyflow} shows where three verification requests leave the calculation. The check at the top covers the signature encoding and the bounds on z. If these checks succeed, the controller has to complete the row calculations and the digest comparison before giving a decision.

{figure:verifyflow} Decision paths and measured execution times for three verification requests

Three Level 5 requests illustrate the effect of early checks. In group 5, case 62 produced a matching digest in 14,945 clocks. Case 61 also reached the digest comparison but returned an invalid decision after 15,154 clocks. Case 64 returned an invalid decision in 2,121 clocks without reaching that comparison. A negative result alone therefore gives little indication of how much arithmetic the verifier performed.

### Concurrent execution and memory stalls

The controller tables assign each clock to one phase. An individual engine can be working during several of those phases. {ref:timeline} shows these intervals directly for the Level 5 cases. The horizontal axis starts when the command is accepted. The two panels have different time scales because signing takes longer.

{figure:timeline} Concurrent engine activity for Level 5 key generation and signing

A horizontal interval in {ref:timeline} marks time for which an engine was occupied. The intervals include waits within that engine. During the key generation example, the hash and arithmetic units were occupied together for 9,280 clocks out of 11,785. For the signing example, Process and the arithmetic unit overlapped for 4,393 clocks. Adding the individual activity counts would charge these clocks twice.

{ref:activity} gives the underlying activity counts for one request of each type at each level. The elapsed column gives the interval seen by the caller. The other columns measure occupancy inside that interval.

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

To identify where the sampling path has to pause, the diagnostic also records whether a word was available but could not advance. {ref:pauses} gives these counts at three points between Keccak and the memory writer.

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

### Measurement method

The evaluation distinguishes three quantities. Simulation gives the number of clocks needed by a particular input. Timing analysis gives the period that the implemented circuit can meet on the selected device. The development board also provides a measurement of the time spent transferring a request and receiving its result.

The simulation interval begins on the edge that accepts the command and ends on the edge that accepts completion. The difference between the two edge numbers gives the elapsed clocks. The testbench presents buffered input words as the core becomes ready and accepts the key or signature words without inserting periodic pauses. Input transfers during execution and the last output transfer are included. Preparing the input files and checking the captured bytes on the host are outside the interval.

The full simulation record of 11 December 2026 contains 345 requests drawn from the supported NIST ML-DSA test vectors. For each level it includes 25 key pairs, 60 signatures and 30 verification decisions. The key and signature outputs account for 1,054,960 bytes. Comparison with the expected results confirmed the encoded bytes, the 18 positive and 72 negative decisions and the 70 recorded verification digests. The cycle counts were read from the individual completion records and checked against the case log.

The more detailed activity measurements came from a separate replay of 15 requests in Questa 2024.1. The replay used the same inputs for those requests and reproduced each recorded interval. It also reproduced the 38,056 output bytes and six verification digests in that subset. The replay and the saved full run have different source identifiers. Agreement on these requests supports the use of these examples to explain the schedule. The statistics for all 345 requests remain those of the saved run.

### Artix-7 clock and resource utilisation

The standalone accelerator was implemented in Vivado 2018.2 for the Artix-7 XC7A200T in the FBG484 package, speed grade 3. The clock period was set to 5.880 ns, equivalent to 170.068 MHz. Synthesis retiming was disabled. After placement and routing, the worst setup slack was −0.019 ns. A further physical optimisation pass improved it to +0.007 ns. {ref:timing} gives the checks for the implementation saved after that pass.

{table:timing} Timing checks on the Artix-7 core
| Check | Result | Interpretation |
| Clock period | 5.880 ns | Equivalent to 170.068 MHz |
| Worst setup slack | +0.007 ns | Data arrive before the setup limit |
| Worst hold slack | +0.095 ns | Data remain stable beyond the hold limit |
| Total setup and hold violations | 0.000 ns | No failing endpoints in either check |
| Worst pulse width slack | +1.890 ns | Minimum pulse width requirement met |
| Routed nets | 60,460 of 60,460 | No routing errors reported |

The smallest setup margin in {ref:timing} is seven picoseconds. The limiting path in Process takes 5.429 ns from its source to its destination, including 2.261 ns in logic and 3.168 ns in routing. The remaining timing budget also has to accommodate the clock paths, uncertainty and the receiving register. The reported frequency therefore describes the internal clock requirement met by this implementation. The external data pins were excluded from synchronous input and output timing. A board interface operating at this frequency would require its own timing analysis.

{ref:area} groups the resources by function. The first four entries show how much of the shared datapath is devoted to generating data, performing arithmetic, processing results and moving them through memory. The controller entries account for scheduling each operation.

{table:area} Resources attributed to the Artix-7 implementation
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

The tool reports utilisation at each level of the hierarchy, where some logic can be shared across boundaries. The complete design count comes from the top level. Of the 44,985 lookup tables (LUTs), 43,973 implement logic, 900 store data and 112 implement shift registers. Fifteen 36 Kbit memories and seven 18 Kbit memories account for the 18.5 block RAM (BRAM) tiles.

The shared datapath accounts for about four fifths of the logic. To identify which circuits contribute most, {ref:detail} separates selected units inside that datapath. The NTT entry here excludes its memory transfer circuit.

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

### Operation latency and throughput

At a clock period T in nanoseconds, a request requiring C clocks occupies the core for CT nanoseconds. The reciprocal of the mean time gives the ideal rate for a continuous series of requests with no additional delay between them. For a collection of requests this calculation uses the total elapsed clocks divided by the number of requests. Taking the mean of individual rates would give excessive weight to short requests.

{math} t (µs) = C × T / 1000,      R (operations/s) = 10^{6} / t (µs)

For example, the 25 Level 2 key generation requests required 118,596 clocks. Their mean of 4,743.84 clocks corresponds to 27.894 µs at 5.880 ns per clock. This gives approximately 35,850 key pairs per second before allowing for retirement, the next command or communication with a host.

{ref:latency} uses the clock of 170.068 MHz and the simulated intervals. The minimum signing time describes the fastest observed input. The mean includes every retry. Verification is reported twice because the cost of processing a valid signature can differ from the cost of rejecting an invalid one.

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

{ref:attempts} plots each measured signing interval against the number of attempts made for that request. The increasing separation of the levels shows how the cost of the larger matrix and vectors recurs on each attempt.

{figure:attempts} Signing clocks and the number of attempts for all 180 signatures

Requests with the same number of attempts occupy different heights in {ref:attempts}. Some attempts end during the response check, while others reach a later residual check. The message length also varies. A single constant cost per retry would overlook both effects. The longest measured signing requests took 147,308, 210,546 and 170,723 clocks at Levels 2, 3 and 5. These are observations from the selected messages and keys. They do not establish an upper bound for signing.

Verification has a different source of variation. Each level contains six valid and 24 invalid signatures. Of the 72 invalid signatures, 52 reached a digest calculation and 20 ended earlier. At Level 5 the six earlier exits averaged only 2,121 clocks, compared with 14,126 clocks for the other 18 invalid signatures. Their presence brings the overall mean below the time normally needed to accept a valid signature.

{ref:verdicts} separates invalid signatures that reach the digest calculation from those rejected earlier. Comparing the first two bars at each level shows the cost of reaching the final check.

{figure:verdicts} Mean verification clocks grouped by decision and whether a digest was produced

The separation in {ref:verdicts} matters when estimating the cost of checking signed software. A device receiving mostly authorised updates would usually have to complete the digest comparison. The valid subset in {ref:latency} gives a more relevant indication for that use than the mean of a test collection deliberately containing many invalid inputs.

### FPGA deployment on the DE1-SoC

The physical experiment used a DE1-SoC board containing a Cyclone V 5CSEMA5F31C6 device. The core has separate parallel interfaces for commands, data and completion. A computer connected through the board’s USB port cannot drive all these signals directly. The board controller converts each request from the JTAG stream into the transfers described in {ref:ports}. {ref:deployment} shows where the data are buffered and which portion of the transaction the FPGA counter measures.

{figure:deployment} DE1-SoC communication and the interval measured by the core clock counter

A phase locked loop (PLL) derives the nominal 85 MHz core clock from the 50 MHz board oscillator. The reset circuit holds the controller in reset until the PLL has locked. The onboard USB Blaster II carries the request and reply over JTAG. The control logic and the accelerator operate in the programmable logic of the device.

Before starting the calculation, the board controller stores the input frames in a memory of 2,048 words, each 64 bits wide. It then presents the command to the core. Once the core accepts the command, a 32 bit counter measures the elapsed clock periods. The controller presents a buffered input word whenever the selected operation can receive it and stores key or signature words in a separate memory of 1,024 words.

A Level 5 key generation request illustrates the size of the output buffer. Its 2,592 byte public key and 4,896 byte secret key require 7,488 bytes, or 936 words. Both fit in the buffer before any result has to be sent to the computer. The counter stops at completion. The host can then read the status, clock count and output data without extending the measured core interval.

The board controller and its two buffers form part of the implementation measured in {ref:cyclone}. The clock used during the physical experiment and the frequency estimated by the timing analyser serve different purposes. Only the former is used to convert the board counts into time.

{table:cyclone} DE1-SoC board implementation in Quartus Prime Lite 25.1
| Quantity | Result | Scope |
| Placed logic | 32,070 ALMs | Adaptive logic modules in the fitted board design |
| Registers | 28,454 | Board interface and accelerator |
| Memory and arithmetic | 88 M10Ks, 8 DSPs | Includes the board buffers |
| Clock generation | 1 PLL | Reported core clock of 85.01 MHz |
| Setup and hold slack | +1.806 ns, +0.074 ns | Worst margins over four timing corners |
| Lowest reported Fmax | 100.42 MHz | Internal clock estimate across those corners |

The top level in {ref:cyclone} includes the data buffers and interface needed to operate the board. The frequency estimate applies to the timed clock paths. It does not qualify the external JTAG link at that frequency. An adaptive logic module (ALM) and an Artix lookup table have different structures, so the two logic counts cannot be converted into a percentage area saving.

Two intervals are available for each board request. The core time in {ref:board} is calculated by dividing the hardware count by 85 clocks per microsecond. The host time is measured in milliseconds and includes communication. Each mean uses the same number of requests per level as the corresponding simulation category.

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

### Accounting for the difference in signing cycles

Across 180 signing requests, the board recorded 368,866 more clocks than the later simulation. The differences totalled 116,156 clocks at Level 2, 157,508 at Level 3 and 95,202 at Level 5. A clock frequency determines the duration of a cycle. To explain a change in the number of cycles, the work scheduled between command acceptance and completion must also be examined.

Three simulations recorded on 10 December trace the same nine signing requests through successive changes to the controller and sampler. Level 3, group 3, case 41 is particularly useful because the first attempt succeeded in all three runs. The board measured 18,420 clocks for this request. The first simulation reproduced that count, and the final simulation reproduced the 17,887 clocks in the later full run. {ref:signtrace} separates the parts of the schedule that changed. The internal counts come from simulation. The board counter recorded only the total.

{table:signtrace} Controller clocks for Level 3 signing, group 3, case 41
| Activity | Earlier schedule | Row overlap | Row overlap and grouped readout |
| Start and finish decomposition | 512 | 94 | 94 |
| Wait for the challenge | 454 | 454 | 338 |
| Run the forward transform of y | 1,390 | 1,391 | 1,391 |
| All remaining clocks | 16,064 | 16,064 | 16,064 |
| Total | 18,420 | 18,003 | 17,887 |

The earlier controller waited for each of six rows to be split into high and low parts. With overlap, it began the next row while Process finished the previous one. This reduced the time spent in the decomposition states by 418 clocks. The transform occupied one additional clock, leaving a net saving of 417. The final schedule returned four challenge coefficients together and also changed when matrix sampling began. The wait for the challenge fell by 116 clocks. Together the two measured reductions account for the 533 clock difference in this request.

The earlier simulation reproduced eight of the nine board counts. In the remaining request, Level 3 group 3 case 31, it took 38,974 clocks against 38,530 on the board. All nine final counts agreed with the later full simulation. The traces establish how the revised schedule shortened signing in the measured examples. They leave the 444 clock exception unexplained and do not establish how much of the full difference arose from each change. A complete breakdown would require a trace of all 180 requests using the design revision programmed on the board.

### Comparison with processor implementations

The software results from Chapter 3 provide two useful points of reference. The reference C implementation gives the cost of following the algorithm on a general purpose processor. The AVX2 implementation uses instructions that operate on several data items at once [20]. A meaningful performance comparison has to consider the clock frequency of each implementation as well as its cycle count.

{ref:software} compares the mean signing counts with the clock a processor would need to match the calculated core time. The desktop measurements use the earlier Dilithium version described in Chapter 3.

{table:software} Mean signing cycles and processor frequency for equal execution time
| Level | C cycles | AVX2 cycles | FPGA cycles | C (GHz) | AVX2 (GHz) |
| 2 | 1,355,434 | 333,013 | 39,152.88 | 5.89 | 1.45 |
| 3 | 2,348,703 | 529,106 | 51,460.32 | 7.76 | 1.75 |
| 5 | 2,856,803 | 642,192 | 70,960.00 | 6.85 | 1.54 |

The last two columns in {ref:software} are calculated thresholds. Dividing a software cycle count by the corresponding FPGA time in nanoseconds gives the processor frequency in GHz at which the two times would be equal, assuming a fixed software cycle count. At Level 2 the AVX2 calculation is 333,013 / 230,219 ≈ 1.45 GHz. A processor sustaining a higher rate for this workload could complete the arithmetic sooner.

The embedded implementation gives a different comparison. The Cortex-M4 implementation in pqm4 averages 3,943,121 cycles for ML-DSA-44 signing [23]. This is about 101 processor cycles for each clock used by the FPGA on its Level 2 signing workload. The much greater cycle cost of scalar software helps explain the interest in a dedicated accelerator for an embedded system. These calculations use published workloads, with an earlier version of Dilithium in the desktop study. Establishing an application speedup requires the same algorithm revision, keys, messages and transfer boundary on both systems.

### Comparison with LightHD and other hardware implementations

LightHD provides a useful comparison because both designs use four butterfly units, two Keccak cores and eight DSP blocks [17]. The common choice of arithmetic resources raises a more specific question. How much time does each design spend completing an operation once the costs of moving and preparing data are included?

The small secret transform illustrates a difference in where the work takes place. LightHD obtains the first stage results during sampling and rearranges them for the next stage. Here the sampler stores compact signed coefficients. The first stage calculation takes place as the transform reads that representation. This allows the same input path to handle a newly sampled secret in key generation and a decoded secret supplied for signing. It also leaves the original coefficients available for inclusion in the secret key.

{ref:units} compares lookup tables and flip flops (FFs) for related functions. Each study groups its control and transfer circuits differently.

{table:units} Resource counts for related functions in LightHD and the combined core
| Function | LightHD LUTs | LightHD FFs | This core LUTs | This core FFs |
| Hash engine | 6,019 | 3,220 | 11,730 | 3,579 |
| Polynomial arithmetic | 2,601 | 2,730 | 6,562 | 2,503 |
| Sampling | 4,035 | 1,157 | 3,083 | 3,235 |
| Process | 2,328 | 2,185 | 7,842 | 3,353 |

LightHD reports the key generation and signing hardware [17, Table II]. In {ref:units} the present polynomial count covers the NTT core alone. The sampler excludes the writer and decoder. Process includes transfer logic and verification support. These differences prevent a separate estimate of the cost of verification.

For a weighted area comparison, Ni et al. assign one equivalent slice to four LUTs or eight flip flops, 100 to each DSP and 200 to each BRAM tile [17, Table III]. Applying the same weights to the complete accelerator gives the following estimate.

{math} 44985 / 4 + 22971 / 8 + 8 × 100 + 18.5 × 200 ≈ 18618

The equivalent number of slices (ENS) is a weighted estimate of resource use. Subtracting the 10,088 ENS of the LightHD signer would also count differences in hashing, sampling and arithmetic as verifier costs.

{ref:maincomp} compares complete operations. The area column identifies which functions each implementation includes. The key below the table gives the order of the four performance figures.

{table:maincomp} Comparison of complete operations, clock frequency and hardware resources by security level
| Design and venue | Device | Area scope | Level | Cycles (thousands) | Clock (MHz) | Time (µs) | Rate (operations/s) | LUTs | FFs | DSPs | BRAM | ENS |
| C. Zhao [31]~TCHES 2022 | Zynq 7000~XC7Z020 | All three | 2 | 4.2 / 8.4 / 31.6 / 4.4 | 96.9 | 43.1 / 86.3 / 326.1 / 45.6 | 23,202 / 11,587 / 3,067 / 21,930 | 29,998 | 10,366 | 10 | 11 | 11,995 |
| C. Zhao [31]~TCHES 2022 | Zynq 7000~XC7Z020 | All three | 3 | 5.9 / 11.4 / 49.5 / 6.2 | 96.9 | 60.4 / 117.6 / 510.8 / 63.8 | 16,556 / 8,503 / 1,958 / 15,674 | 29,998 | 10,366 | 10 | 11 | 11,995 |
| C. Zhao [31]~TCHES 2022 | Zynq 7000~XC7Z020 | All three | 5 | 8.8 / 15.8 / 55.3 / 9.0 | 96.9 | 90.5 / 163.0 / 570.9 / 93.3 | 11,050 / 6,135 / 1,752 / 10,718 | 29,998 | 10,366 | 10 | 11 | 11,995 |
| Wang [28]~TVLSI 2022 | Zynq 7000 | All three~FPGA only | 2 | 7.8 / 12.2 / 52.0 / 7.7 | 159 | 48.8 / 76.7 / 327.3 / 48.3 | 20,492 / 13,038 / 3,055 / 20,704 | 18,558 | 7,342 | 10 | 17 | 9,957 |
| Wang [28]~TVLSI 2022 | Zynq 7000 | All three~FPGA only | 3 | 13.0 / 17.5 / 89.2 / 11.2 | 159 | 81.6 / 110.1 / 561.1 / 70.6 | 12,255 / 9,083 / 1,782 / 14,164 | 19,614 | 8,466 | 10 | 21 | 11,162 |
| Wang [28]~TVLSI 2022 | Zynq 7000 | All three~FPGA only | 5 | 20.2 / 24.3 / 93.7 / 15.9 | 159 | 126.9 / 152.8 / 589.4 / 99.8 | 7,880 / 6,545 / 1,697 / 10,020 | 20,973 | 9,677 | 10 | 28 | 13,053 |
| Gupta [32]~TCAS I 2023 | Artix-7~XC7A200T~grade 2 | All three | 5 | 63.2 / 113.9 / — / 67.9 | 163 | 387.0 / 699.0 / — / 416.0 | 2,584 / 1,431 / — / 2,404 | 13,975 | 6,845 | 4 | 35 | 11,749 |
| Li [33]~TCAS II 2024 | Artix-7 | All three | 2 | 4.4 / 9.8 / 30.1 / 5.0 | 130 | 33.9 / 75.4 / 231.5 / 38.5 | 29,499 / 13,263 / 4,320 / 25,974 | 32,320 | 9,734 | 24 | 14 | 14,497 |
| Li [33]~TCAS II 2024 | Artix-7 | All three | 3 | 7.3 / 14.8 / 49.5 / 8.0 | 130 | 56.1 / 113.8 / 380.7 / 61.6 | 17,825 / 8,787 / 2,627 / 16,234 | 32,320 | 9,734 | 24 | 14 | 14,497 |
| Li [33]~TCAS II 2024 | Artix-7 | All three | 5 | 10.9 / 20.2 / 55.2 / 12.7 | 130 | 83.8 / 155.4 / 424.6 / 97.6 | 11,933 / 6,435 / 2,355 / 10,246 | 32,320 | 9,734 | 24 | 14 | 14,497 |
| H. Zhao [34]~HOST 2024 | Artix-7~XC7A200T | All three | 2 | 3.9 / — / 12.8 / 4.2 | 119 | 33.0 / — / 108.0 / 36.0 | 30,303 / — / 9,259 / 27,778 | 30,304 | 13,559 | 16 | 28 | 16,471 |
| H. Zhao [34]~HOST 2024 | Artix-7~XC7A200T | All three | 3 | 6.5 / — / 21.4 / 6.9 | 119 | 54.0 / — / 180.0 / 58.0 | 18,519 / — / 5,556 / 17,241 | 30,304 | 13,559 | 16 | 28 | 16,471 |
| H. Zhao [34]~HOST 2024 | Artix-7~XC7A200T | All three | 5 | 10.9 / — / 27.6 / 11.5 | 119 | 91.0 / — / 232.0 / 97.0 | 10,989 / — / 4,310 / 10,309 | 30,304 | 13,559 | 16 | 28 | 16,471 |
| Cui [35]~TC 2025 | Artix-7 | All three | 2 | 4.8 / — / 28.8 / 5.2 | 191 | 25.1 / — / 150.1 / 27.2 | 39,841 / — / 6,662 / 36,765 | 52,888 | 31,213 | 38 | 11 | 23,124 |
| Cui [35]~TC 2025 | Artix-7 | All three | 3 | 7.9 / — / 48.6 / 8.5 | 191 | 41.4 / — / 254.5 / 44.5 | 24,155 / — / 3,929 / 22,472 | 52,888 | 31,213 | 38 | 11 | 23,124 |
| Cui [35]~TC 2025 | Artix-7 | All three | 5 | 11.8 / — / 54.7 / 12.5 | 191 | 61.8 / — / 286.4 / 65.4 | 16,181 / — / 3,492 / 15,291 | 52,888 | 31,213 | 38 | 11 | 23,124 |
| LightHD [17]~TC 2026 | Artix-7~XC7A200T | KeyGen,~Sign | 2 | 4.2 / 12.2 / 41.4 / 5.5 | 212.8 | 19.7 / 57.3 / 194.5 / 25.8 | 50,761 / 17,452 / 5,141 / 38,760 | 20,623 | 13,854 | 8 | 12 | 10,088 |
| LightHD [17]~TC 2026 | Artix-7~XC7A200T | KeyGen,~Sign | 3 | 6.4 / 17.8 / 68.6 / 8.2 | 212.8 | 30.1 / 83.6 / 322.4 / 38.5 | 33,223 / 11,962 / 3,102 / 25,974 | 20,623 | 13,854 | 8 | 12 | 10,088 |
| LightHD [17]~TC 2026 | Artix-7~XC7A200T | KeyGen,~Sign | 5 | 10.6 / 25.6 / 82.9 / 12.4 | 212.8 | 49.8 / 120.3 / 389.3 / 58.3 | 20,080 / 8,313 / 2,569 / 17,153 | 20,623 | 13,854 | 8 | 12 | 10,088 |
| This work~ML-DSA | Artix-7~XC7A200T~grade 3 | All three | 2 | 4.7 / 12.6 / 39.2 / 5.7 | 170.068 | 27.9 / 73.9 / 230.2 / 33.7 | 35,850 / 13,539 / 4,344 / 29,713 | 44,985 | 22,971 | 8 | 18.5 | 18,618 |
| This work~ML-DSA | Artix-7~XC7A200T~grade 3 | All three | 3 | 7.5 / 17.8 / 51.5 / 8.1 | 170.068 | 44.0 / 104.9 / 302.6 / 47.3 | 22,710 / 9,530 / 3,305 / 21,123 | 44,985 | 22,971 | 8 | 18.5 | 18,618 |
| This work~ML-DSA | Artix-7~XC7A200T~grade 3 | All three | 5 | 11.7 / 25.0 / 71.0 / 11.7 | 170.068 | 68.5 / 147.0 / 417.2 / 68.6 | 14,595 / 6,802 / 2,397 / 14,575 | 44,985 | 22,971 | 8 | 18.5 | 18,618 |

Order within each group of four values is KeyGen / best Sign / mean Sign / Verify. A dash marks an unavailable result. BRAM counts are in tiles.

The comparison follows the operation order of Ni et al. [17, Table III]. Wang et al. use a separate combined design at each level, with the Arm processor outside the area count. Gupta et al. report Level 5 only. The LightHD area covers key generation and signing. Its verification time comes from a separate verifier. The present design uses one implementation for all three levels and operations.

The best signing entries for Wang and Li follow the secondary comparison in [17]. For H. Zhao et al. the two signing figures in the original table distinguish reused keys from new keys. Only the latter are shown here [34, Table III]. For C. Zhao et al., the best signing entry uses a prepared key and the mean includes a new key, following the distinction in Chapter 3. The entries for this core use the minimum observed signature time and the full mixture of verification decisions. The studies differ in algorithm revision, message size, key preparation and the selection of signatures. These figures describe the reported workloads.

The times for C. Zhao et al. use their integer cycle counts at 96.9 MHz. The Wang mean times use the combined module at 159 MHz [28]. Rates for the published designs are calculated from their displayed times. For the present core, the unrounded measurements in {ref:latency} are used before the results are rounded for display.

The strongest result relative to LightHD occurs in Level 3 signing. The mean of 51,460 clocks is about 25.0% below the reported 68,600. At the respective clocks, the difference narrows to 302.6 µs against 322.4 µs, about 6.1%. At Level 5, the mean falls from 82,900 to 70,960 clocks, yet the lower clock frequency of the present design leaves its time about 27.9 µs longer. LightHD also completes key generation faster at every level.

The distinction between the best and mean signing results affects the architectural interpretation. At Level 3 the fastest requests take about 17,800 clocks in both designs. Their mean counts are much further apart. A difference in the number of attempts, the cost of failed attempts or the inputs could all contribute. Isolating the effect of the first stage transform would require a controlled comparison with the same attempt sequence on both implementations.

For Level 5 key generation the present core requires about 11,653 clocks against the 11,800 reported by Cui et al. [35]. The present implementation uses 30 fewer DSP blocks and 7.5 more BRAM tiles. The 191 MHz design still returns the key pair sooner. H. Zhao et al. [34] obtain a larger reduction in signing time with a dedicated circuit for sparse products. The cost of using four general butterfly units throughout the signing calculation is particularly visible after the challenge becomes available.

### Comparison across FPGA families

ML-DSA-OSH also implements the three ML-DSA parameter sets in one design. Its target device belongs to a different FPGA family. {ref:platform} therefore compares the clock counts separately, without assuming that the same implementation frequency is attainable on both devices.

{table:platform} Separate comparison with the combined ML-DSA-OSH implementation [38]
| Parameter set | Platform | Key clocks | Mean signing clocks | Verify clocks |
| ML-DSA-44 | ZCU102 | 4,872 | 24,283 | 6,637 |
| ML-DSA-44 | This core | 4,743.84 | 39,152.88 | 5,723.63 |
| ML-DSA-65 | ZCU102 | 8,291 | 32,800 | 9,730 |
| ML-DSA-65 | This core | 7,488.64 | 51,460.32 | 8,051.27 |
| ML-DSA-87 | ZCU102 | 14,033 | 37,592 | 14,642 |
| ML-DSA-87 | This core | 11,652.88 | 70,960.00 | 11,668.13 |

ML-DSA-OSH in {ref:platform} targets Zynq UltraScale+ with a 230 MHz constraint, 54,942 LUTs, 29,309 flip flops, 16 DSPs and 29 block RAMs. The present design uses fewer key generation clocks at each level. Signing takes more clocks at every level. The verification comparison is sensitive to the proportion of invalid inputs. For instance, the Level 2 mean of 5,724 clocks rises to 7,186 when restricted to valid signatures, reversing its position relative to the published 6,637.

## Architectural contributions

The three contributions concern how the accelerator shares hardware, reuses storage and schedules work. Each addresses a point where one calculation could otherwise delay the next.

### Sharing the transform across key generation and signing

Key generation samples small secret coefficients. Signing decodes them from a secret key. Both operations store the same compact representation, so one transform circuit can handle both sources. It performs the first stage while reading the coefficients, leaving the originals available for key encoding. The compact path requires 224 issue clocks instead of 256 per eligible polynomial ({ref:issues}). How much of this saving reaches the caller depends on when the next polynomial becomes available.

### Releasing storage as each consumer finishes

Once the arithmetic unit has read the last word of a matrix entry, the sampler can refill its slot while the row is still being accumulated. Nine slots consequently serve 56 entries in Level 5 key generation. Signing also reuses mask storage. Once the transformed mask is available in bank 2, a low commitment row can occupy the original location. The response calculation uses the transformed copy later ({ref:reuse}).

### Overlapping row processing with arithmetic

While Process separates a row into high and low parts, the arithmetic unit can begin the next matrix product. The controller waits only when the next inverse transform needs to overwrite the previous row. In the signing example in {ref:signtrace}, this change reduced elapsed time by 417 clocks even though all six rows still required decomposition.

### Performance limits and further work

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
