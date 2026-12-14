# Functional Verification

This chapter describes how the ML-DSA accelerator was tested in simulation and on the DE1-SoC board. The principal checks concern the values computed by the hardware, the order in which it transfers them and the decisions it makes when a request cannot complete normally. The results cover key generation, signing and verification at Levels 2, 3 and 5.

## Verification objectives and strategy

The accelerator described in Chapter 4 shares arithmetic units and memory across several activities. During key generation, for example, the multiplier can read one matrix entry while the sampler prepares another. A correct public key shows that the calculation succeeded for the particular input and schedule applied. It gives little information about what happens if the receiver pauses, a memory response arrives later or two sampling jobs finish in reverse order.

The verification strategy therefore combines checks at three levels. A module test can supply a coefficient exactly at a rounding boundary. An integration test can check that the coefficient reaches the correct memory location. A complete operation test can establish whether the resulting key agrees with a published answer. Each level answers a different engineering question.

The testbench also counts how often particular conditions occur. Each counter corresponds to a coverage bin. For example, a bin can record how often a Level 3 request completes successfully. A nonzero count shows that the test exercised that condition.

{ref:scope} summarises the evidence used in this chapter. The device under test (DUT) is the hardware instance connected to the testbench. For integrated tests it is the complete Dilithium core. A focused test may instead instantiate the particular circuit whose inputs need to be controlled.

{table:scope} Verification scope and evidence
| Scope | Stimulus and observation | Evidence of a correct result |
| Individual unit | Apply chosen messages, coefficients or memory requests directly to a unit. | Digest bytes, arithmetic results, memory replies or error indications agree with their references. |
| Integrated RTL | Issue commands at the core interface and observe selected internal transfers. | Intermediate values, output words and completion records belong to the intended request. |
| Complete operations | Replay published inputs and collect the full outputs. | The encoded keys, signatures and decisions agree with the published answers. |
| Physical FPGA | Send the requests over JTAG and inspect the replies on the host. | Returned frames and decisions match the expected values for the same requests. |

The verification plan assigns an identifier to each requirement. The prefixes KG, SG and VF distinguish key generation, signing and verification. One requirement can need many cases. For example, KG-C01 asks whether the core reproduces the supported published key pairs. Its 75 inputs provide 75 opportunities to detect a mismatch, but a pass completes one requirement.

## UVM verification environment

The integrated testbench uses the Universal Verification Methodology (UVM). Its main purpose here is to separate the generation of requests from observation of the hardware. A driver can present a word for several clocks while the DUT waits for space. The checker needs to know which clock actually transferred the word.

{ref:uvmflow} shows the two paths through the environment. The left path supplies requests to the DUT. The right path compares observations with answers prepared before simulation. The dashed outlines identify the UVM environment and its agent. The interface and DUT are instantiated in the SystemVerilog top module, outside the UVM classes.

{figure:uvmflow} Integrated UVM environment and its connections to the production core

### Selecting tests and creating transactions

The simulation launcher, run_uvm.do, selects the verification plan tests and prepares their data. It passes the name and directory of each selected test to the simulator. The configuration object loads the input records into a queue and remembers the start and end of each test. The scoreboard reads the expected files separately in the same order. A file identifier and the case count allow the testbench to detect incompatible input and answer files before driving the DUT.

The UVM test class dilithium_regression_test creates the environment and starts a sequence for each selected range. A sequence describes which items to send and in what order. Each item is a transaction containing the operation, parameter set, job identifier and data for one request. It can also specify when to interrupt a transfer or apply reset. The sequencer supplies these items to the driver as the driver requests them.

For example, a run containing KG-C01 followed by KG-C02 places the 75 published cases at positions 0 to 74. The 21 custom cases occupy positions 75 to 95. The first custom request has local case number zero, yet its answer occupies position 75 in the combined list. The hardware job identifier travels with the command and serves a separate purpose. The scoreboard checks that the identifier returned by the DUT belongs to that command. Reusing an identifier after reset must not select an earlier answer.

### Driving and observing the interface

The agent groups the sequencer, driver and monitor. In active mode the driver generates stimulus and the monitor observes the interface. The passive configuration retains the monitor and omits the driver and sequencer. The integrated regression uses the active configuration because it has to supply commands, input frames and receiver readiness.

The top module connects the DUT pins to dilithium_if. A virtual interface gives the UVM classes access to this same set of signals. The driver places a request on the command pins and keeps it available until the DUT accepts it. For signing and verification it then sends the required input frames. The driver also acts as the receiver of key or signature words, which allows a test to delay acceptance deliberately.

The monitor samples the pins at each rising clock edge. A transfer occurs when valid and ready are both high. If ready is low, the sender must hold a valid word and its associated fields. Counting every clock with valid high would duplicate that word in the reconstructed output.

### Comparing results and recording coverage

The monitor publishes observed events through its analysis port. The environment connects this port to the scoreboard. An event can describe command acceptance, an input or output word, a selected internal value, completion or return to idle. The scoreboard uses the event type to decide which check to perform. This allows the hardware to take a different number of clocks for different inputs.

The scoreboard keeps a separate byte position for each output object. On a transfer it verifies the word index, the number of valid bytes and the final word marker. It then compares the valid bytes with the corresponding part of the expected object. A mismatch can be reported while the DUT is still sending the object. At completion the scoreboard also checks the status, job identifier and final lengths.

A completed job retires when the core finishes releasing the request and can return to idle. The scoreboard publishes a checked result through its accepted port to the coverage collector. This ordering prevents an incorrect data word from earning credit merely because it appeared on the interface. Reset tests have an additional requirement. The scoreboard records the interruption and checks the following recovery before counting the recovery combination.

The focused UVM tests use a different arrangement. The sampler test drives controlled input words and compares the resulting packets. For selected memory, transform and processing tests, keygen_focused_test supervises a hardware test module, compares its captured fields with the expected file and checks the required coverage. These tests can force local conditions that would be difficult to obtain by searching for a particular 256 bit seed. Their coverage databases describe different hardware instances.

## Reference results and transaction checking

### Published answers and custom inputs

The published cases come from the NIST Automated Cryptographic Validation Protocol (ACVP) server repository [40]. The project records revision FIPS204 and the source snapshot beginning 2972def23bf9. Each operation has a JSON prompt file containing the inputs and a results file containing the corresponding answers. The preparation script prepare_nist.py joins records by test group and case number. This is a known answer test. The expected value is fixed before the hardware runs. Retaining both numbers makes it possible to trace a mismatch to the original data.

For the selected external interface cases, the hardware receives the message and context and constructs the formatted message. For the internal interface it receives an already formatted message. The selected cases exclude prehashed messages and requests that supply the message representative μ directly. These are different input conventions. An internal request still requires the core to calculate μ.

The signing set includes 15 cases for each combination of two message interfaces and two choices of signing randomness at each level. Deterministic signing fixes the randomness input to zero. The other cases supply the random bytes with the vector. Replaying those bytes makes an exact signature comparison possible. Generating new random bytes during the run could produce a different valid signature.

For custom inputs, golden.py prepares the selected cases and calls a separate executable for each parameter set. These executables use the project’s C reference in dilithium-sw-model/ref, including the signing routines in sign.c [18]. Other checks use direct calculations, including scalar rounding and hashing of captured bytes. The reference files are prepared before the integrated UVM run. The scoreboard does not start a software signing operation each time a word arrives.

{ref:refbytes} shows how the inputs and answers separate before the run. The lower panel gives the first word of an actual key generation request. It places the bytes in the order in which the scoreboard consumes them.

{figure:refbytes} Preparation of input and answer files and byte comparison for the first public word

Published answers provide an external check on both the hardware and the preparation process. A calculation made from the project’s own model has a different limitation. If the model and RTL interpret a field in the same incorrect way, they may agree with one another. The published cases, direct calculations and checks on transferred data reduce this dependence.

### One complete KeyGen transaction

The first KG-C01 record in the input file corresponds to Level 2, group 1, case 1. The preparation script places its seed in the input file and the published public and secret keys in the expected file. The sequence supplies case zero to the driver. The driver selects key generation, level code zero and job identifier 65,500. The monitor records the command on the edge at which the core accepts it.

The first captured public word is F239EC0E6F80890B in hexadecimal. The least significant byte, 0B, is byte zero. The next byte is 89. The complete sequence appears in {ref:refbytes}. Reversing the byte order would make the first comparison fail even though the same 64 bits were present.

The public key contains 1,312 bytes, so 164 full words must arrive. The key type then changes, the index returns to zero and 320 words carry the 2,560 byte secret key. The captured file contains all 484 words. The scoreboard checks the last marker separately for each key, since a correct total length could still conceal a misplaced boundary.

In this UVM run the core presented completion after 7,917 clocks. The receiver accepted it at clock 7,923. The six intervening clocks exercise the completion interface. These values describe this particular UVM run. Chapter 4 uses a separate simulation with the transfer conditions of the board benchmark.

### Reading an observed transfer

{ref:measured} uses the clock samples saved during the diagnostic replay of group 1, case 1. Each column represents one rising edge. The lower trace is high only when the key output is valid and the receiver is ready. The other three traces show activity within the hash and sampling hardware.

{figure:measured} Recorded activity at the first four public key transfers in the diagnostic replay

The four transfers at clocks 55 to 58 carry the 32 byte public seed. The second hash activity interval begins at clock 57 and the sampler is active at clock 58. The final seed transfer can therefore coincide with work on a later part of the key. At clock 59 the transfer trace falls. Since this trace combines valid and ready, it cannot by itself identify which signal changed. The interface monitor retains the separate signals for that check.

## Verification of the shared hardware

### SHAKE processing and concurrent requests

The two hash cores must produce the specified bytes even when their requests have different lengths. A message ending exactly at the absorption boundary still needs the prescribed padding. An output request extending beyond one block requires another permutation. Both boundaries can expose errors in counters that short requests leave untouched.

The dedicated Keccak environment uses two monitored contexts. Its scoreboard pairs expected and observed transactions and its coverage collectors record the mode and request conditions. The separate NIST comparison applies short message, long message and variable output files for SHAKE128 and SHAKE256 [5]. The comparison script checks the returned bytes for both cores against the published answers. The measured scope is SHAKE. The results give no separate coverage figure for fixed length SHA3 digests.

{ref:modules} distinguishes the earlier unit regressions from the integrated results in the following sections. A unit regression uses its own test configuration and coverage model. Its percentage cannot be assigned to the complete core.

{table:modules} Archived unit verification results and their measurement boundaries
| Environment | Result | Meaning of the measurement |
| Keccak UVM | 453 and 451 passed samples | Combined functional coverage was 88.47% under the two core model. |
| Keccak vector comparison | 6,364 outputs matched | Two core outputs per published SHAKE case. |
| Sampler vector test | 104 of 104 jobs matched | 76 completed, 24 expected errors and four reset interruptions. The comparison checked 19,456 coefficients. |
| NTT UVM | 748 of 748 jobs passed | 191,488 coefficients matched. The reported functional score was 100% across the 32 checked group types. |
| NTT vector comparison | 18 of 18 cases passed | 4,608 coefficients matched across direct transforms, products and identities. |

The two Keccak sample counts in {ref:modules} sum to 904. These are UVM transactions. The 6,364 output comparisons come from a separate replay. They cannot be used as additional samples in the UVM coverage calculation.

### Sampling and coefficient order

A matrix candidate uses 23 bits. Only values below the modulus q = 8,380,417 are legal. A rejected candidate must leave the next output position free. Checking the range alone would miss an implementation that dropped the first legal value after a rejection.

KG-A04 applied q − 1, q, q + 1, the largest 23 bit value and consecutive rejections. Two jobs produced 512 checked coefficients and covered five boundary conditions. KG-A05 applied all 16 possible four bit inputs at each of the two secret sampling bounds. Its scalar calculation determined which inputs to keep and which signed value each should produce. All 32 combinations were exercised.

KG-A10 followed the accepted secret values into the compact representation consumed by the transform. It compared 224 regrouped words, then checked 3,584 transform coefficients using those words. Together these three focused sampler tests passed 18 jobs and hit 3,621 of 3,621 defined bins. Of these, 3,584 describe regrouping positions and values alone. The count therefore measures this particular interface in much greater detail than it measures rejection.

KG-A06 checked how the sampler responds when two jobs share the hardware. The test applied single and paired requests and delayed one core. Six jobs passed and all four targeted conditions occurred.

The archived sampler run also examined the alignment of the random mask used in signing. A field can start in one input word and finish in the next. Losing the remaining bits changes the next coefficient and may shift every subsequent value. The 18 bit alignment group reached 76 of its 89 bins. The 20 bit group reached all 53. Across the 23 sampler groups, including scheduling, errors and recovery, the run reached 1,122 of 1,721 bins (65.19%). These figures come from the module environment in {ref:modules}.

### Transform and processing checks

A transform changes the order and representation of the coefficients. Testing a forward transform followed by an inverse can reveal lost information, but two matching ordering errors might cancel. The vector tests therefore include separate expected forward and inverse outputs as well as round trips and products. The UVM scoreboard receives expected and observed items in separate queues and compares the 256 coefficients of each paired job.

KG-A11 used inputs including zero, the maximum legal residue, a single nonzero coefficient at either end of the polynomial and alternating signs. All 7,680 coefficients in 30 jobs agreed with the reference. KG-A17 checked whether a source location could be reused after the transform released it and before final completion. This distinguishes the time at which the last input is consumed from the time at which the last output is written.

KG-A15 applied every integer from zero through 8,380,416 to the production rounding circuit. A separate calculation checked the high part, signed low part and encoded low field. The distinction is important at a remainder of 4,096. This value belongs to the positive end of the permitted interval. The next input increases the high part and gives a low part of −4,095. The sweep covers the complete legal scalar input domain of this rounding function. It does not exhaust the combinations of coefficients entering a butterfly or the complete accelerator.

KG-A16 extended the processing check to 240 directed words. It varied the active lane and checked addition, rounding, tags and errors. Decomposition, coefficient bounds and hint generation were also exercised during signing. Verification exercised the use of hints when reconstructing the value to hash. The complete signature and verdict checks give indirect evidence for these functions where a separate intermediate comparison was unavailable.

### Memory arbitration and protocol assertions

A memory request may be delayed without being lost. The checker must retain its address and expected data until a reply is accepted. If reset cancels a request, the old reply must not be assigned to the first command after reset. The focused tests exercise these cases at the bank interface.

{ref:memtests} groups the memory tests by the failure that each would detect. Counts of reads, replies and held clocks describe different events and can overlap.

{table:memtests} Directed checks on shared memory and completion ownership
| Test | Condition applied | Evidence from the passing test |
| KG-A07 | Overlap secret and matrix writes in the same bank and in different banks. | 112 exact readbacks per layout and five of five bins. |
| KG-A18 | Reverse the two completion orders and supply foreign, premature or duplicate replies. | Both orders credited the correct jobs. Invalid replies raised a fault without extra credit. |
| KG-M04 | Issue conflicting accesses. | Eleven conflicts were serialised and 10,651 reads matched. |
| KG-M05 | Pause responses and interrupt pending work. | 20,708 replies, 8,947 held read checks and 24 reset discards. |
| KG-M06 | Renew the two port reservations on different clocks. | 48 split renewals and 48 reservation checks. |
| KG-M08 | Read boundary locations and supply an invalid range. | All 24 legal cases and the invalid range check passed. |

The monitor also checks the interface rules on every relevant edge. It records a stalled transfer with the expression held_key = vif.key_valid_o && !vif.key_ready_i. When this expression is true, the monitor saves the identifier, key type, index, byte count, final marker and data. On the following edge it checks that valid remains high and that all saved fields are unchanged. This check also applies on the edge when ready returns high. A change on that edge would deliver the wrong word to the receiver.

The integrated monitor implements such rules with procedural checks that report a fatal UVM error. The RTL also contains immediate assertions. For example, the challenge sampler checks alignment for a grouped read and requires initialisation and eight sign bytes before using the selected context. The tests in {ref:memtests} report observed behaviour. The available reports do not provide a separate percentage of assertion conditions exercised.

## Key generation results

### Command acceptance and seed expansion

Key generation has a deterministic input and output relation. With the same seed and parameter set, changing the job identifier or delaying a transfer must leave both keys unchanged. Changing the parameter set changes the dimensions supplied to the hash and the lengths of the resulting keys [2].

KG-C01 checked 25 published cases per level. The scoreboard compared 433,600 public and secret key bytes across the 75 requests. KG-C02 used seven constructed seeds, including all zeros, all ones, alternating byte patterns and ascending and descending byte sequences. The C reference supplied the answers for all 21 combinations with the three levels. The comparison covered a further 121,408 bytes.

A correct final key does not show where a discrepancy first arose if another case fails. KG-A01 therefore checked the 32 seed bytes and the two matrix dimensions entering SHAKE256. KG-A02 checked all 128 output bytes and then checked their stored values. Across the three levels these tests examined 102 input bytes and 384 expansion bytes. A difference at the input points to command capture or formatting. A correct hash output followed by incorrect stored bytes instead directs attention to the transfer into the controller.

{ref:kgcases} links the other command and recovery checks to the conditions applied by the driver. The counts refer to completed records unless an interruption is stated explicitly.

{table:kgcases} Passing command and recovery checks for key generation
| Plan tests | Condition applied | Observed result |
| KG-C04, KG-C05 | Repeat a seed under different timing, then reuse a seed across levels. | Three repeated pairs matched. Three cases at different levels matched their respective keys. |
| KG-C06, KG-C07 | Exercise identifier wraparound and offer another request while busy. | Six identifier cases passed. Three short offers were blocked and three held successors were accepted. |
| KG-C08, KG-C10 | Change the command pins after acceptance and vary unrelated input streams. | Three cases per test retained the original request and expected output. |
| KG-C09, KG-C11 | Send reserved codes and test the first available edge after reset. | Both command errors and recovery were observed. Three fresh requests started after reset. |
| KG-C12 | Delay transfers and compare the resulting keys. | Six completed requests and 34,688 matching key bytes. |
| KG-R03, KG-R04 | Reset during a held output, an outstanding read or concurrent hashing. | Eighteen interrupted requests followed by fifteen checked key pairs and three successful verification recoveries. |

KG-C08 illustrates why the monitor checks the stimulus as well as the answer. On the falling edge after command acceptance the driver inverts the command fields. The monitor confirms the change reached the pins. The scoreboard still expects the key pair for the original seed. Without the observation of the changed pins, the same output could also result from a test that never applied the disturbance.

### Matrix generation and key encoding

For the three parameter sets, one complete matrix contains 16, 30 or 56 polynomials. Applying one case per level gives 102 matrix entries. KG-A03 compared all 102 × 256 = 26,112 coefficients. KG-M02 tracked reuse of the nine matrix slots. These tests examine different properties of the same stream. The sampler must generate the right coefficient, and the controller must preserve the entry until its final consumer has read it.

KG-A09 checked 4,096 transformed secret coefficients. KG-A12 observed the order of products and accumulation within each row. KG-A14 checked 4,608 positions as the inverse result was combined with the second secret vector. KG-M01 examined the use of all four banks. KG-M03 compared 720 packed writes and 720 subsequent reads, corresponding to 18 public rows of 40 words. KG-M07 changed the level from 5 to 2 and back to 5 to check that the smaller request did not inherit the previous dimensions.

Two consumers use the public key. The host receives its bytes and the hash unit consumes the same sequence to generate the digest stored in the secret key. If only one consumer pauses, the other must not receive the same word twice. The checks in {ref:kgpack} follow the data across both paths.

{table:kgpack} Passing checks on encoded keys, the public key digest and output timing
| Tests | Property checked | Recorded evidence |
| KG-P01 to KG-P03 | Decode fields that cross word boundaries and check the public to secret key transition. | 9,216 decoded coefficients, three key transitions and 82 field boundaries. |
| KG-P04 to KG-P06 | Pause the host, the hash unit or both. Release the two consumers in different orders. | Nine host stalls, nine hash stalls and nine simultaneous stalls. Both release orders occurred. |
| KG-P07 | Reconstruct the public key from transferred words and calculate its SHAKE256 digest. | All three digests matched bytes 64 to 127 of the captured secret key. |
| KG-P08 to KG-P10 | Pause selected words, hold completion or accept every output immediately. | Eighteen word stalls, six held completion clocks per case and three continuously ready cases. |

The additional calculation in KG-P07 uses the bytes the caller actually received. A successful comparison connects the public output to the digest inside the secret key. A comparison against the originally prepared public key alone would not exercise this relationship between the two captured outputs.

## Signing results

### Message preparation and input error handling

A signing transaction supplies an encoded secret key, the message data and 32 bytes of signing randomness. The driver sends the secret key first. The message frame begins again at word index zero. An error in this boundary can cause the signing logic to hash an unintended sequence even when the correct message bytes are present on the bus.

SG-C06 checked the formatted lengths 135, 136, 137, 271, 272, 273, 407, 408 and 409 bytes. These lengths lie immediately below, at and above one, two and three SHAKE256 rate blocks. The test checked the formatted bytes, the 64 byte message representative μ and the resulting signature. All nine lengths passed.

SG-C10 supplied equivalent external and preformatted messages in three pairs. SG-C11 deliberately changed the interpretation of the input by supplying already formatted bytes in external mode or changing the prefix in internal mode. Each suite checked six requests and 384 digest bytes. The expected value was calculated for the bytes each mode should hash.

{ref:sginput} separates commands rejected before computation from faults detected while receiving a frame. Every malformed request has an expected response. A test passes only when the DUT produces that response and meets the recovery conditions.

{table:sginput} Signing command, input framing and recovery results
| Tests | Disturbance or control | Passing evidence |
| SG-C03, SG-C04 | Repeat signing with different timing and supply new keys and messages. | Six repeat requests matched. Three new signatures matched and also passed a software verification check. |
| SG-C12 | Invalid level, context or combined length. | 2,308 commands returned status 1 without starting work. Three recovery signatures matched. |
| SG-C14, SG-C15 | Change accepted fields, offer a second command or vary unrelated inputs. | Six command cases and three isolation cases passed. |
| SG-I04, SG-I05 | Change key indices, byte counts or end markers and offer an extra word. | 18 and 54 malformed cases returned key errors. Each suite also passed three recoveries. |
| SG-I06, SG-I07 | Corrupt the message tail or break the indexing between frames. | 72 malformed tails and nine index errors gave the expected responses. Six recovery jobs passed. |
| SG-I08, SG-I09 | Change unused bytes or suspend a partial frame for 129 clocks. | Three valid jobs passed. Six interrupted frames were reset and retried successfully. |
| SG-Z03 | Reuse a cancelled identifier with different inputs, a new level or a different operation. | Nine interruptions and nine matching recoveries. |

Truncation deserves separate treatment. A missing word can represent a temporary delay on a valid and ready interface. In SG-I09 the driver intentionally stops supplying words. The test checks the waiting interval, applies reset and then reuses the identifier. The 129 clocks describe the stimulus. They do not specify a timeout required by ML-DSA.

### Arithmetic and rejection decisions

A signing attempt can fail an internal bound check even when the command and secret key are valid. The controller must discard that candidate and use a new mask. The host should see a signature only after an attempt satisfies all checks.

SG-A05 compared 26,112 matrix coefficients across three requests. SG-A06 compared each accumulated row after every product, the inverse result and the two parts of the decomposition. The count of 39,936 coefficients consists of 102 intermediate sums and three further polynomials for each of 18 rows, each containing 256 coefficients. The monitor also required row processing to overlap arithmetic on the next row. SG-A09 checked 185 SHAKE bytes and 1,536 challenge coefficients before and after transformation.

The retry tests distinguish a successful first attempt from a signature produced after repeated rejection. SG-R01 checked three first attempt signatures and the next mask index. SG-R02 and SG-R03 used selected inputs from the NIST ACVP signing assurance tables [41]. The project calculated the expected rejection order separately using its Python arithmetic. The published checks on the final signatures and the locally calculated order provide different evidence.

{ref:retryorder} presents the observed reasons in time order. Each cell in the lower panel represents a rejected attempt. The position of a cell gives its attempt number. Cell width has no relation to execution time.

{figure:retryorder} Recorded rejection sequences and the first accepted signature in each test

In SG-R02 the first candidate needed too many hints. The second failed the residual bound, the third failed the response bound and the fourth failed the correction bound. The fifth succeeded. At Level 2 each attempt consumes four mask indices. The next index was therefore 5 × 4 = 20. The scoreboard checked this value and all 2,420 signature bytes.

SG-R03 exercised 64 consecutive rejections, comprising 31 response failures and 33 residual failures. The 65th attempt produced the expected 3,309 byte Level 3 signature. The next index was 65 × 5 = 325. Checking the order matters because a controller could count the correct number of retries while rejecting at the wrong step.

### Signature encoding and output stalls

SG-P01 decoded the challenge digest, response polynomials and hint rows of three captured signatures. SG-P04 paused the receiver at selected positions and checked 23 held words. SG-P06 held completion for six clocks per case and confirmed that a competing start remained blocked for three clocks.

SG-P07 held the cryptographic inputs fixed while varying the signature receiver. The periodic receiver accepted words during eight of every 17 clocks. The delayed receiver waited for the first valid word and then withheld readiness for 96 clocks. {ref:sgstall} gives the measured time from command acceptance to completion becoming valid. The later acknowledgement of completion is excluded.

{table:sgstall} Signing latency under four receiver schedules in SG-P07, in clocks
| Level | Ready early | Always ready | Periodic | Delayed | Extra clocks with periodic stalls |
| 2 | 12,588 | 12,588 | 12,933 | 12,684 | 345 |
| 3 | 17,887 | 17,887 | 18,356 | 17,983 | 469 |
| 5 | 25,050 | 25,050 | 25,699 | 25,146 | 649 |

At Level 3 the periodic run took 18,356 − 17,887 = 469 additional clocks. The monitor counted 469 clocks with an offered signature word waiting for the receiver. The same relation held at the other two levels. With delayed readiness, the increase was exactly 96 clocks at each level. All 12 cases passed and 41,424 signature bytes matched. For these requests the recorded output waits account for the additional latency.

## Signature verification results

### Distinguishing rejection from a hardware error

Verification accepts a public key, a signature and message data. The monitor observes the accepted words in that order. The scoreboard checks the status of the completed operation before interpreting the validity bit. Successful execution can legitimately return either a valid or an invalid verdict.

A correctly framed signature can contain an illegal encoding. The verifier may reject it before calculating the final challenge digest. A different signature may pass the initial checks and fail only when the reconstructed digest is compared with the supplied challenge. An input transfer error or an internal hardware fault requires separate treatment. Neither counts as a correct cryptographic rejection merely because the validity bit is low.

VF-C01 replayed all 90 supported published verification requests in UVM. Six valid and 24 invalid signatures at each level produced the expected decisions. The separate full simulation retained the intermediate digest records used in {ref:verifyout}. These records distinguish the two routes to a negative decision.

{figure:verifyout} Decisions and availability of an intermediate digest in the full verification capture

Seven requests at Level 2, seven at Level 3 and six at Level 5 ended without a digest record. The other 70 requests reached the comparison. For these, the full checker compared the reconstructed digest with the value calculated by the software model. The published verdict supplies the expected final decision. A missing digest record alone cannot identify the precise check that caused an early exit.

### Changing the message and its representation

VF-C02 used three signatures generated with the C reference. Each original message was accepted. The test then changed the message while retaining the corresponding public key and signature. All three changed messages were rejected. These pairs isolate the relationship between a signature and its message without relying on a damaged signature encoding.

VF-C09 repeated the nine SHAKE256 boundary lengths used for signing. All nine message digests matched and all nine requests returned valid decisions. VF-C12 supplied three pairs of equivalent external and internal inputs. Each pair gave the same digest and verdict. Together with VF-C01 these four suites account for 111 completed requests in the merged verification subset.

VF-A02 examined the challenge sampler more closely. All three cases matched 183 SHAKE bytes and 1,536 coefficients before and after the transform. Each level occurred, but none of the cases required a second SHAKE256 output block. The plan therefore records partial evidence and leaves VF-A02 open. This is a concrete example of a test reaching every level bin while an important behaviour remains untested.

## Regression and coverage analysis

### What the coverage model counts

The verification plan, the functional coverage model and the code coverage report use different units. A plan entry asks whether a defined requirement has been checked. A functional coverage bin records whether a selected condition occurred. A code coverage item records whether an instrumented part of the implementation was exercised.

In UVM the coverage collector groups related observations in a covergroup. A coverpoint selects a property such as the security level. Its bins represent the selected values or ranges. A cross records combinations of values. Observing every operation and every level separately would still allow a missing combination, such as signing at Level 5. Crossing the two properties makes that omission visible.

The shared operation group contains three operation bins, three level bins and nine combinations. All 15 were reached. KG-C02 provides a more specific example. Its seven seed patterns and three levels give 21 combinations. The two individual coverpoints and the cross together contribute 7 + 3 + 21 = 31 bins. All were reached. Repeating the same input increments an existing count without covering another combination.

### The merged UVM campaign

The coverage campaign used Questa 2024.1. The integrated simulation launcher selects the regression class, enables coverage and sets simulator seed 20261024. This seed controls simulator randomisation. It is distinct from the cryptographic seed stored in a KeyGen input record. The testbench clock has a period of 6.5 ns for the integrated RTL simulation. That setting defines simulation time and gives no evidence about timing closure on a physical FPGA.

The input and answer files retain a common source identifier. For example, the KG-C01 pair begins with cf5e5b9c65b8 and the 345 case capture uses 49e3bce8ac94. These prefixes identify the records used for the comparisons. The archived runs do not establish a single RTL or C model revision common to every test.

The merged report of 13 December 2026 combines 28 compatible UVM databases. The merge uses totals mode because two earlier runs shared a default test name. The result counts each covered bin once. The number of completed cases in {ref:campaign} comes from the checked records belonging to the actual merge inputs. The table groups cases by their originating test plan, since a recovery command can select another operation.

{table:campaign} Integrated suites contributing to the merged UVM report
| Originating plan | Suites passed | Completed requests | Reset interruptions | Total input records |
| Key generation | 4 | 45 | 18 | 63 |
| Signing | 20 | 2,557 | 15 | 2,572 |
| Verification | 4 | 111 | 0 | 111 |
| Total | 28 | 2,713 | 33 | 2,746 |

All 28 suites in {ref:campaign} passed their prescribed checks. Of the 2,713 completed requests, 252 returned status zero, 2,308 returned the expected command error and 153 returned an expected input error. The latter comprise 75 key errors and 78 message errors. The 33 interrupted requests had separate reset checks and no normal completion. Reporting all 2,746 inputs as successful cryptographic operations would therefore give a misleading account of the work.

The operation covergroup samples normal completions. It recorded 45 key generation, 93 signing and 114 verification results. The verification count includes recovery requests from other plans. The command and outcome checks also retain information about intentional errors. This explains why the group counts and the suite totals answer different questions.

### Functional coverage and remaining combinations

{ref:sharedbins} separates the nine shared groups in the merged database. A filled square represents one distinct condition reached during the campaign. An empty square represents a defined condition with no observation in that database.

{figure:sharedbins} Covered and uncovered bins in the shared functional model

The shared groups account for 124 of 170 bins, or 72.94%. The selected suites enabled another 321 bins. All 321 were reached. The combined result is therefore (124 + 321) / (170 + 321) = 445 / 491, or 90.63%. The report also gives a covergroup score of 91.66%. The 90.63% figure weights every defined bin equally and can be reconstructed directly from the counts.

The test specific contribution is concentrated in a few areas. The signing frame group alone contributes 183 bins. They distinguish the level and selected variation of key or message framing, including deliberately malformed transfers. The large number of exercised frame combinations raises the overall percentage while leaving the shared memory and sequencing gaps visible in {ref:sharedbins}.

Memory activity accounts for 13 of the 46 missed bins. The model records the highest number of active memory ports during a request and crosses that range with the operation. A missing range may indicate that a suitable stimulus has yet to be applied. It could also describe a combination that the schedule prevents. The 13 misses remain in the denominator until reachability has been established. The sequence group contributes another 11 misses, including unobserved operation transitions.

Four signing retry bins were missed. The group contains a range beginning at 16 attempts and a corresponding cross with each of the three levels. SG-R03 reached 65 attempts in a separate simulation. Its database was outside the 28 runs selected for the merge. This explains why direct evidence for a long retry sequence can coexist with four uncovered bins in the merged report.

The model also excludes defined combinations that the interface cannot produce. Verification returns a decision without an encoded output stream, so a stalled encoded verification output is ignored. Both keys end on full eight byte words, so a final key transfer with one to seven bytes is also excluded. The four missed tail combinations that remain deserve a separate review against the fixed signature lengths before any change to the model.

### Completion of the verification plans

{ref:progress} counts each verification requirement once. An entry remains open if only the input data have been prepared or if a required scenario is missing. The results include the focused UVM tests as well as integrated suites with retained evidence. The 28 merged suites form a subset of this work.

{table:progress} Verification plan status at the review date
| Plan | Passed | Defined | Open | Completion |
| Key generation | 47 | 61 | 14 | 77.05% |
| Signing | 25 | 75 | 50 | 33.33% |
| Verification | 4 | 83 | 79 | 4.82% |
| All operations | 76 | 219 | 143 | 34.70% |

Key generation has the broadest evidence. Its 47 completed requirements include 11 command tests, 16 arithmetic and sampling tests, eight memory tests, ten output tests and two reset tests. The 25 signing requirements cover eight command tests, six input tests, three arithmetic tests, three retry tests, four publication tests and one reset test.

The four completed verification requirements cover the published verdicts, altered messages, message length boundaries and the two input conventions. The remaining verification work includes malformed signature fields, interruption during decoding, held decisions and recovery following errors. These cases deserve priority because a correct verdict for an ordinary request gives little information about the next command after an interrupted one.

The 34.70% in {ref:progress} measures completion of the full plans. The functional percentage measures the conditions currently defined in the merged campaign. A new test can complete a plan entry while exercising only existing bins. Conversely, a single command test can exercise hundreds of combinations without completing any of the other requirements.

### Code coverage

A separate diagnostic simulation ran three key generation, six signing and six verification requests. All 15 passed the reference comparison. Questa instrumented statements, branches, conditions, expressions, toggles and inferred state machines. The reported total divides the number of exercised items by the number enabled across the modules and the executable package.

{table:codecov} Code coverage for the 15 request diagnostic simulation
| Instrumented scope | Exercised | Enabled | Coverage |
| DUT modules | 142,655 | 186,662 | 76.42% |
| Shared package | 12 | 107 | 11.21% |
| Combined | 142,667 | 186,769 | 76.39% |

The module count dominates {ref:codecov} because it contains nearly all enabled items. Averaging the two percentages would give the small package the same weight as the complete set of modules. The report applies to this diagnostic build and workload. It does not measure the combined execution of the 76 completed plan tests or the entire published corpus.

## Complete operation and FPGA validation

### Published vector regression

The standalone regression uses the same production interface with a different checking schedule. The testbench records the accepted commands, key and signature words, signing attempts, rejection events, verification digests and completion records. Once the capture closes, compare_nist_outputs.py reconstructs the results and compares them with the prepared answers. A message indicating that capture has finished confirms only that the requested records have been written. The final comparison determines whether the outputs matched.

{ref:nistfull} reports the complete supported set in the archived 11 December simulation. Each level contributes 25 key pairs, 60 signatures and 30 verification decisions. The byte column counts both keys and the signature outputs. A verification decision is counted separately.

{table:nistfull} Published ML-DSA cases checked in the full RTL simulation
| Level | Key pairs | Signatures | Valid | Invalid | Output bytes | Failed cases |
| 2 | 25 | 60 | 6 | 24 | 242,000 | 0 |
| 3 | 25 | 60 | 6 | 24 | 348,140 | 0 |
| 5 | 25 | 60 | 6 | 24 | 464,820 | 0 |
| Total | 75 | 180 | 18 | 72 | 1,054,960 | 0 |

The complete comparison in {ref:nistfull} passed all 345 cases. For example, the Level 2 byte count is 25 × (1,312 + 2,560) + 60 × 2,420 = 242,000. In addition to the published outputs the checker compared the 70 intermediate verification digests available in the capture.

The full regression and the UVM plans share some inputs. The 75 cases used by KG-C01 and the 90 cases used by VF-C01 therefore cannot be added to the full set as new published inputs. For signing, the standalone regression establishes the result for the 180 published signatures. The corresponding SG-C01 UVM input files were prepared, but a completed SG-C01 UVM result was unavailable. That plan entry remains open.

### Functional validation on the DE1-SoC

{ref:boardcheck} shows where the comparison occurs in the board experiment. The host prepares the request and retains the answer. The FPGA receives the command and input frames over the onboard USB Blaster II connection. It executes the operation and returns its own result through the same link.

{figure:boardcheck} Request and comparison paths in the physical FPGA experiment

The host checks the response header, returned job identifier, status, frame lengths and data. For key generation and signing it compares the returned bytes with the expected objects. For verification it compares the decision with the expected verdict. A missing reply, a nonzero error status or an unexpected identifier is a failed exchange regardless of the apparent value of the decision bit.

The board record of 9 December documents 345 passing requests. Both keys matched in 75 cases, all 180 signatures matched and the board returned the expected 18 positive and 72 negative decisions. The host record supports an output comparison. It does not expose the internal coefficient streams or the per stage observations available in simulation.

The two runs agree on the required outputs but differ in signing cycles. The comparison in Chapter 4, Section 4.4.5, accounts for 533 clocks in one request through changes in the signing schedule. In the earlier simulation, eight of the nine requests reproduced the board counts. The remaining request took 444 clocks longer in simulation. The evidence does not resolve the complete difference across 180 requests. The board results therefore describe the recorded implementation and cannot establish the execution time of a later revision.

## Conclusions and scope of the results

The strongest evidence for complete operations is the agreement with the published outputs across all three parameter sets, in simulation and in the recorded FPGA experiment. The internal checks establish additional properties that an output comparison cannot show directly. They include preservation of a matrix entry until its last read, correct handling of delayed words and the sequence of rejection decisions before a signature is released.

The remaining work is largest in the verification controller. A useful next step is to combine a malformed signature with a held result, then follow it immediately with a valid request. The checker would need to establish that the first request produced the intended decision or error and that no data from it affected the second. Repeating these cases with interruptions would address both the operation sequence and recovery gaps in the shared model.

The results establish functional agreement for the cases and observations described here. They provide no exhaustive proof of the controller state space, cryptographic security, resistance to side channel leakage or resistance to deliberate physical faults. Timing closure requires the separate implementation evidence of Chapter 4. Use of published ACVP cases does not confer official cryptographic validation.

## References

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[18] CRYSTALS team, CRYSTALS-Dilithium, reference and AVX2 implementations. Local reference directory, Git tree 91865ef1cd9d166effdbad6f0ba5f398e1b5103c. Upstream repository accessed 14 Dec. 2026. https://github.com/pq-crystals/dilithium

[40] National Institute of Standards and Technology, “ACVP-Server,” ML-DSA FIPS 204 JSON test vectors, revision 2972def23bf9, July 2026. https://github.com/usnistgov/ACVP-Server/tree/2972def23bf9f3680c2c531561ed9bdd0f1086ad/gen-val/json-files

[41] C. Celi, Ed., “ACVP ML-DSA JSON Specification,” Internet-Draft draft-celi-acvp-ml-dsa-01, Dec. 2026, Sec. 6.1.2, Tables 1 and 2. https://pages.nist.gov/ACVP/draft-celi-acvp-ml-dsa.html#section-6.1.2
