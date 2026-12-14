# Functional Verification

This chapter describes how the ML-DSA accelerator was tested in simulation and on the DE1-SoC board. The principal checks concern the values computed by the hardware, the order in which it transfers them and the decisions it makes when a request cannot complete normally. The results cover key generation, signing and verification at Levels 2, 3 and 5.

## Verification objectives and strategy

The accelerator described in Chapter 4 shares arithmetic units and memory across several activities. During key generation, for example, the multiplier can read one matrix entry while the sampler prepares another. A correct public key shows that the calculation succeeded for the particular input and schedule applied. It gives little information about what happens if the receiver pauses, a memory response arrives later or two sampling jobs finish in reverse order.

The verification strategy therefore combines checks at three levels. A module test can supply a coefficient exactly at a rounding boundary. An integration test can check that the coefficient reaches the correct memory location. A complete operation test can establish whether the resulting key agrees with a published answer. Each level answers a different engineering question.

During each test the monitor records what the hardware actually did. The scoreboard checks these observations against the expected result. The coverage collector then records the conditions under which the check passed. For example, it can associate a correctly generated key with the seed pattern, security level and delays applied by the receiver.

{ref:scope} summarises the evidence used in this chapter. The device under test (DUT) is the hardware instance connected to the testbench. For integrated tests it is the complete Dilithium core. A focused test may instead instantiate the particular circuit whose inputs need to be controlled.

{table:scope} Verification scope and evidence
| Scope | Stimulus and observation | Evidence of a correct result |
| Individual unit | Apply chosen messages, coefficients or memory requests directly to a unit. | Digest bytes, arithmetic results, memory replies or error indications agree with their references. |
| Integrated RTL | Issue commands at the core interface and observe selected internal transfers. | Intermediate values, output words and completion records belong to the intended request. |
| Complete operations | Replay published inputs and collect the full outputs. | The encoded keys, signatures and decisions agree with the published answers. |
| Physical FPGA | Send the requests over JTAG and inspect the replies on the host. | Returned frames and decisions match the expected values for the same requests. |

The test identifiers in this chapter follow the verification plans. The prefixes KG, SG and VF identify key generation, signing and signature verification respectively. A test groups cases that address the same requirement. For example, KG-C01 applies published seeds at each supported level and checks the resulting key pairs.

## UVM verification environment

The integrated testbench uses the Universal Verification Methodology (UVM). Its main purpose here is to separate the generation of requests from observation of the hardware. A driver can present a word for several clocks while the DUT waits for space. The checker needs to know which clock actually transferred the word.

{ref:uvmflow} shows the two paths through the environment. The left path supplies requests to the DUT. The right path compares observations with answers prepared before simulation. The dashed outlines identify the UVM environment and its agent. The interface and DUT are instantiated in the SystemVerilog top module, outside the UVM classes.

{figure:uvmflow} Integrated UVM environment and its connections to the production core

### Selecting tests and creating transactions

The simulation launcher, run_uvm.do, selects the verification plan tests and prepares their data. It passes the name and directory of each selected test to the simulator. The configuration object loads the input records into a queue and remembers the start and end of each test. The scoreboard reads the expected files separately in the same order. A file identifier and the case count allow the testbench to detect incompatible input and answer files before driving the DUT.

The UVM test class dilithium_regression_test creates the environment and starts a sequence for each selected range. A sequence describes which items to send and in what order. Each item is a transaction containing the operation, parameter set, job identifier and data for one request. It can also specify when to interrupt a transfer or apply reset. The sequencer supplies these items to the driver as the driver requests them.

Consider a run that selects KG-C01 followed by KG-C02. The configuration places the published KeyGen requests first and appends the custom seed patterns. The scoreboard reads the answers in the same order. Although each file starts its own case numbering, each request has a unique position in the combined queue. The job identifier on the hardware interface serves a different purpose. It allows the scoreboard to check which command produced the result, even when a test reuses an identifier after reset.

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

For the selected external interface cases, the hardware receives the message and context and constructs the formatted message. For the internal interface it receives an already formatted message. In both modes the core calculates the message representative μ from the formatted data.

The signing vectors cover both message interfaces at each level. For deterministic signing, the randomness input is zero. For randomised signing, the driver supplies the random bytes specified in the vector. Replaying those bytes makes an exact comparison possible because the reference model and the hardware start with the same inputs.

For custom inputs, golden.py prepares the selected cases and calls a separate executable for each parameter set. These executables use the project’s C reference in dilithium-sw-model/ref, including the signing routines in sign.c [18]. Other checks use direct calculations, including scalar rounding and hashing of captured bytes. The reference files are prepared before the integrated UVM run. The scoreboard does not start a software signing operation each time a word arrives.

{ref:refbytes} shows how the inputs and answers separate before the run. The lower panel gives the first word of an actual key generation request. It places the bytes in the order in which the scoreboard consumes them.

{figure:refbytes} Preparation of input and answer files and byte comparison for the first public word

Published answers provide an external check on both the hardware and the preparation process. A calculation made from the project’s own model has a different limitation. If the model and RTL interpret a field in the same incorrect way, they may agree with one another. The published cases, direct calculations and checks on transferred data reduce this dependence.

### One complete KeyGen transaction

The first published request in KG-C01 illustrates the complete check. It belongs to Level 2, group 1, case 1. The preparation script writes the seed to the input file and the published key pair to the expected file. The driver presents the seed, level and job identifier with the KeyGen command. The monitor records the values on the edge when the core accepts the command.

The first captured public word is F239EC0E6F80890B in hexadecimal. The least significant byte, 0B, is byte zero. The next byte is 89. The complete sequence appears in {ref:refbytes}. Reversing the byte order would make the first comparison fail even though the same 64 bits were present.

The scoreboard advances through the expected public key as each word arrives. At the final public word it checks the length and the end marker. The key type then changes and the word index returns to zero for the secret key. Checking this transition matters because the combined length could be correct even if the hardware placed the boundary between the keys in the wrong position.

The receiver delayed acceptance of the completion record in this run. The monitor checked that the status and identifier remained stable throughout the delay. Both keys matched the published bytes, and the identifier returned at completion matched the accepted command.

### Reading an observed transfer

{ref:measured} uses the clock samples saved during the diagnostic replay of group 1, case 1. Each column represents one rising edge. The lower trace is high only when the key output is valid and the receiver is ready. The other three traces show activity within the hash and sampling hardware.

{figure:measured} Recorded activity at the first four public key transfers in the diagnostic replay

The four transfers at clocks 55 to 58 carry the 32 byte public seed. The second hash activity interval begins at clock 57 and the sampler is active at clock 58. The final seed transfer can therefore coincide with work on a later part of the key. At clock 59 the transfer trace falls. Since this trace combines valid and ready, it cannot by itself identify which signal changed. The interface monitor retains the separate signals for that check.

## Verification of the shared hardware

### SHAKE processing and concurrent requests

The two hash cores must produce the specified bytes even when their requests have different lengths. A message ending exactly at the absorption boundary still needs the prescribed padding. An output request extending beyond one block requires another permutation. Both boundaries can expose errors in counters that short requests leave untouched.

The dedicated Keccak testbench follows each core separately. Its scoreboard pairs an observed transaction with the expected transaction for the same core. This allows the cores to finish in a different order when their messages or requested output lengths differ. The coverage collectors record the operating mode and the conditions of each request.

A separate comparison used the published SHAKE128 and SHAKE256 vectors for short messages, long messages and variable output lengths [5]. For each input, the checker compared the bytes from each core with the published output. {ref:modules} summarises how the unit tests checked the hash, sampler and transform hardware.

{table:modules} Checks applied directly to the shared computational units
| Unit | Input or condition | Observed behaviour |
| Keccak | Concurrent requests with separate input and output streams. | The scoreboard associated each returned result with the correct request. |
| SHAKE | Vary the message and requested output length. | Both cores reproduced the published bytes in order. |
| Sampler | Supply valid streams, deliberately invalid requests and reset interruptions. | The coefficients matched the reference for valid inputs. The error and reset responses matched the expected outcomes. |
| NTT | Apply forward and inverse transforms to known polynomials. | The scoreboard matched the value and position of each output coefficient. |
| Polynomial arithmetic | Test products and transform identities using prepared vectors. | The calculated polynomials agreed with the expected results. |

For the hash cores, comparing the output stream in order checks the transition from one output block to the next. A repeated or skipped byte at this boundary changes the comparison even when the total output length is correct.

### Sampling and coefficient order

A matrix candidate uses 23 bits. Only values below the modulus q = 8,380,417 are legal. A rejected candidate must leave the next output position free. Checking the range alone would miss an implementation that dropped the first legal value after a rejection.

KG-A04 placed candidates just below, at and above the modulus in the same stream. It also included consecutive rejections. The sampler retained the legal values in their original order. KG-A05 exercised every possible input nibble for each supported secret sampling bound. A scalar reference calculation determined whether to keep the nibble and which signed coefficient it represented.

KG-A10 followed the accepted secret coefficients into the transform. The checker first compared the regrouped words with the expected packing. It then compared the transformed coefficients produced from those words. The results agreed at both points, linking the sampler’s output format to the ordering expected by the transform.

KG-A06 exercised the sampler with a single job and with concurrent jobs. Delaying one core made the streams progress at different rates. The matrix stream resumed with its partial input intact while the other core held a completion. The coefficients arrived in the expected order.

The mask sampler also has to preserve fields split across input words. When a word ends part way through a coefficient, the remaining bits must come from the following word. The sampler tests checked field alignment for the 18 bit and 20 bit mask formats used in signing. The comparison followed successive coefficients so that a shift at one boundary would be visible in the later values.

### Transform and processing checks

A transform changes the order and representation of the coefficients. Testing a forward transform followed by an inverse can reveal lost information, but two matching ordering errors might cancel. The vector tests therefore include separate expected forward and inverse outputs as well as round trips and products. The UVM scoreboard receives expected and observed items in separate queues and compares the 256 coefficients of each paired job.

KG-A11 applied zero, the maximum legal residue, isolated nonzero coefficients at either end of the polynomial and alternating signs. The resulting coefficients matched the reference. KG-A17 checked when the transform released its source location. The test reused that location after the last input read and checked the result while the transform finished writing its output.

KG-A15 swept the legal coefficient range through the production rounding circuit. A separate calculation checked the high part, signed low part and encoded low field. At a remainder of 4,096, the low part takes its largest positive value. Increasing the input by one raises the high part and changes the low part to −4,095. The circuit agreed with the reference on both sides of this boundary and throughout the sweep.

KG-A16 varied the active lane while applying boundary values to the processing unit. The checker followed the sum, rounded fields, tags and error indications. The signing tests examined decomposition, coefficient bounds and the hints encoded in the signature. The verification tests then exercised the use of hints when reconstructing the value supplied to the hash unit.

### Memory arbitration and protocol assertions

A memory request may be delayed without being lost. The checker must retain its address and expected data until a reply is accepted. If reset cancels a request, the old reply must not be assigned to the first command after reset. The focused tests exercise these cases at the bank interface.

{ref:memtests} links the memory and completion tests to the behaviour observed when requests overlapped, stalled or were interrupted.

{table:memtests} Directed checks on shared memory and completion ownership
| Test | Condition applied | Evidence from the passing test |
| KG-A07 | Overlap secret and matrix writes in the same bank and in separate banks. | The values read back matched the data written in both layouts. |
| KG-A18 | Reverse the two completion orders and supply foreign, premature or duplicate replies. | Both orders credited the correct jobs. Invalid replies raised a fault without extra credit. |
| KG-M04 | Issue conflicting accesses. | The bank served the conflicting accesses in turn and returned the expected data. |
| KG-M05 | Delay responses and reset the bank with requests outstanding. | Held data remained stable. Reset discarded the outstanding replies. |
| KG-M06 | Renew the port reservations on different clocks. | The second port stayed reserved until its turn. The transform read back the correct data. |
| KG-M08 | Read boundary addresses and request a burst beyond the bank. | Lane order and end markers were correct. The bank rejected the invalid range. |

The monitor also checks the interface rules on every relevant edge. It records a stalled transfer with the expression held_key = vif.key_valid_o && !vif.key_ready_i. When this expression is true, the monitor saves the identifier, key type, index, byte count, final marker and data. On the following edge it checks that valid remains high and that all saved fields are unchanged. This check also applies on the edge when ready returns high. A change on that edge would deliver the wrong word to the receiver.

The integrated monitor reports a fatal UVM error if the held word changes. The RTL also contains immediate assertions that check the local state when a particular operation occurs. For example, the challenge sampler checks the address alignment of a grouped read. Before using a context it checks that the context has been initialised and that its sign bytes have arrived.

## Key generation results

### Command acceptance and seed expansion

Key generation has a deterministic input and output relation. With the same seed and parameter set, changing the job identifier or delaying a transfer must leave both keys unchanged. Changing the parameter set changes the dimensions supplied to the hash and the lengths of the resulting keys [2].

KG-C01 used the published NIST seeds and expected key pairs. KG-C02 used constant patterns, alternating bytes, ascending and descending sequences and an irregular pattern. The C reference generated the expected keys for these custom seeds. The hardware reproduced the public and secret keys for both sets of inputs. The ordered patterns also made a reversal of the incoming seed bytes easy to detect.

The testbench checked the intermediate steps of seed expansion as well. KG-A01 compared the seed and matrix dimensions presented to SHAKE256. KG-A02 followed the expanded bytes from the hash output into the controller. Both observations matched the reference. Checking the signals at these points separates an input formatting error from an error in storing the hash result.

The command tests in {ref:kgcases} changed the timing and contents of requests around the acceptance edge. The recovery tests interrupted work and followed the next request through completion.

{table:kgcases} Command acceptance, isolation and recovery during key generation
| Plan tests | Condition applied | Observed result |
| KG-C04, KG-C05 | Repeat a seed under different timing and reuse it at different levels. | Repeated requests produced identical keys at the same level. Each level matched its own reference. |
| KG-C06, KG-C07 | Exercise identifier wraparound and offer a command while the core is busy. | Identifiers followed their requests. A brief offer was blocked and a held command transferred when the core became ready. |
| KG-C08, KG-C10 | Change the command pins after acceptance and vary unrelated inputs. | The keys and completion identifier belonged to the original command. |
| KG-C09, KG-C11 | Send reserved codes and present a fresh command on reset release. | Invalid commands returned the expected errors. The fresh request transferred on the first legal edge. |
| KG-C12 | Vary the level order, seed and readiness of the receiver. | The monitor observed the selected pauses. Both keys and the job identifier matched the request. |
| KG-R03, KG-R04 | Reset during a held output, a pending read or concurrent hashing. | Subsequent key generation and verification requests returned the results for their own inputs. |

KG-C08 illustrates why the monitor checks the stimulus as well as the answer. On the falling edge after command acceptance the driver inverts the command fields. The monitor confirms the change reached the pins. The scoreboard still expects the key pair for the original seed. Without the observation of the changed pins, the same output could also result from a test that never applied the disturbance.

### Matrix generation and key encoding

KG-A03 followed each sampled matrix entry from its row and column indices to its assigned location in memory. The scoreboard compared the committed coefficients against a C reference trace. The monitor then checked the words read back for multiplication. KG-M02 checked that the controller reused a slot only after the NTT had read the entry and retired the command.

KG-A09 compared the transformed secret coefficients with the reference. KG-A12 followed the products contributing to each row and checked their accumulation order. KG-A14 checked the result after the inverse transform was combined with the second secret vector. These observations connected the values read from memory to the coefficients supplied to the rounding circuit.

Two consumers use the public key. The host receives its bytes and the hash unit consumes the same sequence to generate the digest stored in the secret key. If only one consumer pauses, the other must not receive the same word twice. The checks in {ref:kgpack} follow the data across both paths.

{table:kgpack} Key encoding and delivery to the host and hash unit
| Tests | Property checked | Recorded evidence |
| KG-P01 to KG-P03 | Decode fields that cross word boundaries and inspect the change of key type. | Decoded coefficients matched the values before packing. The key type and index changed at the expected boundary. |
| KG-P04 to KG-P06 | Pause the host, the hash unit or both. Vary the order in which they resume. | Each consumer received the public bytes in order. The source released a word after both had accepted it. |
| KG-P07 | Reconstruct the public key from transferred words and calculate its SHAKE256 digest. | The digest matched the corresponding field in the captured secret key. |
| KG-P08 to KG-P10 | Pause selected words, hold completion or accept each output immediately. | Held words and completion fields remained stable. The keys matched under each receiver schedule. |

The additional calculation in KG-P07 uses the bytes the caller actually received. A successful comparison connects the public output to the digest inside the secret key. A comparison against the originally prepared public key alone would not exercise this relationship between the two captured outputs.

## Signing results

### Message preparation and input error handling

A signing transaction supplies an encoded secret key, the message data and 32 bytes of signing randomness. The driver sends the secret key first. The message frame begins again at word index zero. An error in this boundary can cause the signing logic to hash an unintended sequence even when the correct message bytes are present on the bus.

SG-C06 varied the formatted message length around SHAKE256 block boundaries. A message that fills a block exactly requires the padding to start in a fresh block. A slightly shorter message leaves room for padding, while a longer message carries data into the next block. The test compared the formatted bytes, the message representative μ and the resulting signature with the reference for each length.

SG-C10 supplied the same message through the external and internal interfaces. The corresponding signatures agreed when the formatted bytes were identical. SG-C11 then supplied an already formatted message in external mode and changed the prefix of a message in internal mode. The digest followed the bytes specified by the selected mode. The scoreboard checked the digest using a separate SHAKE256 calculation and the signature against the C reference.

{ref:sginput} separates commands rejected before computation from faults detected while receiving a frame. Every malformed request has an expected response. A test passes only when the DUT produces that response and meets the recovery conditions.

{table:sginput} Signing command, input framing and recovery results
| Tests | Stimulus | Observed response |
| SG-C03, SG-C04 | Repeat signing with different timing and supply new keys and messages. | Repeated inputs produced the same signature. Signatures for new inputs also passed software verification. |
| SG-C12 | Supply an invalid level, context length or combined length. | The controller returned a command error before starting computation. A subsequent valid request produced the expected signature. |
| SG-C14, SG-C15 | Change fields after acceptance, offer another command or vary unrelated inputs. | The core continued signing the accepted request and kept the unrelated input stream blocked. |
| SG-I04, SG-I05 | Change key indices, byte counts or end markers and offer an extra word. | The core reported a key frame error. The signature for the recovery request matched the reference. |
| SG-I06, SG-I07 | Corrupt the message tail or restart indexing within a frame. | The reported error identified the affected frame. Malformed requests produced no signature. |
| SG-I08, SG-I09 | Change unused bytes or suspend a partial frame. | Unused bytes did not affect the signature. After reset, the interrupted request could be issued again. |
| SG-Z03 | Reuse a cancelled identifier with new data, a different level or another operation. | The response matched the new request associated with the identifier. |

SG-I06 and SG-I09 illustrate why the checker distinguishes a malformed word from a delayed word. In SG-I06, the core had already started hashing when it detected an invalid final word. The scoreboard checked the zero bytes used to finish the outstanding SHAKE request, observed its completion and confirmed that the core withheld the signature.

In SG-I09 the driver stopped sending words part way through a frame. A pause is legal on this interface, so the core waited for further input. The test then applied reset and submitted a valid request with the same identifier. Its signature matched the reference for the new input.

### Arithmetic and rejection decisions

A signing attempt can fail an internal bound check even when the command and secret key are valid. The controller must discard that candidate and use a new mask. The host should see a signature only after an attempt satisfies all checks.

SG-A05 checked the sampled matrix coefficients. SG-A06 followed each row through multiplication, accumulation, inverse transformation and decomposition. The scoreboard compared the running sum after each product and checked the high and low parts of the completed row. The monitor also confirmed that processing overlapped arithmetic on the following row.

SG-A09 followed the challenge from the SHAKE output to the transform. The scoreboard checked the bytes consumed when the sampler rejected a position as well as those used to select a position. It then compared the challenge coefficients before and after the NTT. This checks that the sampler advances through the byte stream correctly when it has to choose another position.

SG-R01 checked a signature accepted on the first attempt and the next mask index. SG-R02 and SG-R03 used inputs from the NIST ACVP signing assurance tables [41]. The published signatures supplied the expected final bytes. A separate Python calculation supplied the expected order of rejection decisions.

{ref:retryorder} follows the recorded decisions for SG-R02. Read the upper row from left to right. Each rejection ends the current attempt. The lower row shows the checks that connect these internal events to the signature delivered to the host.

{figure:retryorder} Rejection order and signature release in SG-R02

In SG-R02 the initial candidate required too many hints. Later candidates exceeded the bounds on the corrected low part, the response and the correction polynomial, in that order. The monitor saw no signature transfer during these retries. Once the controller accepted a candidate, the scoreboard compared the signature bytes and the next mask index with the reference.

SG-R03 tested a longer sequence of retries in which the response and corrected low part repeatedly exceeded their bounds. The rejection reasons appeared in the expected order and the final signature matched. Checking the order matters because a controller could reach the expected mask index while discarding a candidate for the wrong reason.

### Signature encoding and output stalls

SG-P01 decoded the challenge digest, response polynomials and hint rows from the captured signatures. SG-P04 paused the receiver at selected positions and checked that the offered word stayed stable. SG-P06 held the completion record and confirmed that the core blocked a competing command until the current request could finish.

SG-P07 repeated the same signing request at each security level while varying when the receiver could accept data. The monitor checked the actual readiness signal. The scoreboard compared the signature and the sequence of attempts against the same reference for each schedule. {ref:sgstall} shows how the interface responded.

{table:sgstall} Signature delivery under different receiver schedules in SG-P07
| Receiver schedule | Driver action | Observed behaviour |
| Early readiness | Assert ready before issuing the command. | The receiver accepted the first signature word as soon as it became valid. |
| Continuous readiness | Keep ready high from command acceptance. | The signature and completion time agreed with the early readiness case. |
| Periodic pauses | Alternate between accepting words and holding ready low. | Each held word remained stable and the transfer resumed at the correct index. |
| Delayed first word | Withhold ready when the first word appears. | The core held the first word and delivered it once when the receiver resumed. |

The accepted signatures and retry decisions agreed across the schedules. In the paused runs, the additional time to completion matched the time for which the receiver held a valid word. This separates delays at the interface from extra work inside the signing algorithm.

## Signature verification results

### Distinguishing rejection from a hardware error

Verification accepts a public key, a signature and message data. The monitor observes the accepted words in that order. The scoreboard checks the status of the completed operation before interpreting the validity bit. Successful execution can legitimately return either a valid or an invalid verdict.

A correctly framed signature can contain an illegal encoding. The verifier may reject it before calculating the final challenge digest. A different signature may pass the initial checks and fail only when the reconstructed digest is compared with the supplied challenge. An input transfer error or an internal hardware fault requires separate treatment. Neither counts as a correct cryptographic rejection merely because the validity bit is low.

VF-C01 replayed the supported NIST verification vectors at each security level. The hardware accepted the valid signatures and rejected the invalid signatures in agreement with the published decisions. The separate full simulation recorded intermediate digests, which allow the observer to distinguish the paths shown in {ref:verifyout}.

{figure:verifyout} Verification outcomes distinguished by the captured digest and completion record

Some invalid requests ended with a negative verdict before a final digest appeared in the capture. For requests that reached the final comparison, the checker compared the reconstructed digest with a software calculation. The capture includes accepted and rejected signatures on this path. In each case the published decision supplied the expected verdict.

### Changing the message and its representation

VF-C02 generated valid signatures with the C reference. The test kept the public key and signature fixed and changed only the message. The hardware accepted each original message and rejected its modified counterpart. This isolates the relationship between a signature and its message because the encoded signature itself remains unchanged.

VF-C09 exercised message lengths immediately below, at and above SHAKE256 block boundaries. The computed message digests matched the reference and the valid signatures passed verification. VF-C12 supplied equivalent external and internal inputs. The message digest and verification decision agreed for each pair.

VF-A02 followed the challenge encoded in a valid signature. The scoreboard checked the SHAKE bytes consumed by the sampler, the positions and signs of the resulting coefficients and their values after the NTT. The intermediate results matched the reference and the controller returned the expected acceptance decision.

## Functional coverage and regression testing

### Relating verification objectives to observed behaviour

The verification plans describe how the accelerator should behave under particular conditions. The coverage model records when those conditions occur during a checked request. For example, a test may ask the driver to pause the receiver. If the receiver pauses while the output is idle, the core never has to hold a valid word. The monitor therefore records a stall when the receiver pauses while the core is presenting a valid word.

The UVM coverage collector groups related observations in a covergroup. Within a group, a coverpoint selects a property such as the security level. A bin represents a chosen value or range of that property. A cross associates properties observed together on the same request. This allows the collector to distinguish a signature held at the output from a key held under the same receiver conditions.

{ref:seedcross} illustrates the cross used in KG-C02. Each row represents a seed pattern supplied to the accelerator. Each column represents a security level. The marks come from the merged functional coverage report. Each mark identifies a combination for which the scoreboard checked the resulting key pair.

{figure:seedcross} Seed patterns and security levels exercised together in KG-C02

An ascending seed illustrates why this distinction is useful. If the order of the seed bytes changes, the hash unit receives a different input. The test checks the resulting keys at each level because the level also determines the dimensions supplied to the hash. The cross retains that association between the seed and the selected parameters.

### Coverage of commands, transfers and recovery

The collector receives the checked result from the scoreboard together with observations gathered while the command was active. These include the input and output waits, the final word format, signing attempts and activity on the memory ports. For a sequence of requests, the collector also retains the preceding operation. This makes a transition from signing to verification distinguishable from consecutive signing requests.

{ref:campaign} shows how the coverage model relates events observed at the interface to the corresponding functional checks. The examples include deliberately invalid commands and interrupted transfers because the correct response depends on the kind of request.

{table:campaign} Functional observations and the tests that produced them
| Behaviour | Observation recorded | Check applied to the result |
| Command acceptance | KG-C08 changed the pins after the command transferred. | The returned identifier and keys belonged to the original request. |
| Receiver backpressure | KG-P08 and SG-P04 held a valid word while the receiver paused. | The data and associated fields remained stable until acceptance. |
| Signing decisions | SG-R01 exercised immediate acceptance. SG-R02 and SG-R03 exercised retries. | The signature, rejection order and next mask index agreed with the reference. |
| Input framing | SG-I07 changed the word index during a key or message transfer. | The status identified the affected frame and the rejected request produced no signature. |
| Reset and reuse | SG-Z03 reused a cancelled job identifier. | The next result agreed with the replacement command and its input data. |
| Verification decision | VF-C02 changed the message while retaining its signature. | The original message was accepted and the changed message was rejected. |

A reset illustrates how the scoreboard and collector work together. The monitor reports the interruption while the request is active. The scoreboard discards the expectation of a normal completion for that request and checks the following command against its own expected result. Recording the recovery after this comparison links the reset to a successful return to service.

### Combining simulation results

The integrated UVM regression ran in Questa. The launcher prepared the input and answer files, selected the regression class and enabled coverage collection. Each test retained its checked requests and timing records. These records allow a reader to follow a coverage observation back to the command that produced it.

The regression combined compatible coverage databases from separate runs. A condition exercised by more than one test retained a single identity in the merged report. For example, a valid signing command can appear in a test of message formatting and again in a test of receiver readiness. Both runs contribute to the signing observation, while their individual covergroups record the different circumstances in which the signature was produced.

The merged results contain successful key generation, signing and verification at each supported security level. They also distinguish expected command errors, input frame errors and interruptions by reset. The scoreboard checks the response required by the test. A malformed message therefore passes its test when the controller reports the expected error and withholds the signature.

### Code coverage in the diagnostic simulation

The diagnostic simulation used the production core to generate keys, sign messages and verify signatures. Questa recorded which statements and branches executed, which conditions and expressions were exercised, which signals changed value and which transitions occurred in the state machines it identified. The report distinguishes the hardware modules from executable logic in the shared package.

Functional and code coverage give different views of the same activity. In the stalled transfer example, the functional check establishes that a valid word stayed unchanged until the receiver accepted it. The code coverage report identifies the logic exercised during the run. The reference comparison then establishes that the transferred bytes formed the expected result.

## Complete operation and FPGA validation

### Published vector regression

The full RTL simulation applied the supported NIST inputs through the production interface. The testbench recorded accepted commands, output words, signing attempts, rejection events, verification digests and completion records. After the simulation, compare_nist_outputs.py reconstructed the outputs from the recorded transfers and compared them with the prepared answers.

The integrated UVM scoreboard compares words during a request. The full simulation preserves the transferred words so that the comparison can be repeated from the capture. For example, the checker reconstructs a signature in word index order and uses the byte count on the final word to exclude unused positions. It then compares the reconstructed signature with the published bytes.

{ref:nistfull} summarises the results for ML-DSA-44, ML-DSA-65 and ML-DSA-87. The inputs covered deterministic and randomised signing, both supported message interfaces and signatures with positive and negative verification decisions.

{table:nistfull} Comparison of complete operations with the published ML-DSA vectors
| Operation | Captured result | Finding |
| Key generation | Public and secret key streams, including the transition between them. | Both encoded keys matched the published pair for the supplied seed and level. |
| Signing | Signature bytes, final word length and completion record. | The signatures matched the published answers for the supplied message, key and randomness. |
| Verification | Completion status, validity decision and the challenge digest when present. | Decisions matched the published verdicts. Captured digests agreed with the software calculation. |

### Functional validation on the DE1-SoC

{ref:boardcheck} shows how the host and FPGA exchanged a request. The host retained the expected answer while the board executed the command. The onboard USB Blaster II carried the request and response over the JTAG connection.

{figure:boardcheck} Request and comparison paths in the physical FPGA experiment

The host first checked the response header, job identifier and completion status. It then used the frame lengths to extract the returned keys or signature. For verification, it read the validity decision from the response. These checks kept a communication error distinct from a valid response rejecting a signature.

The board reproduced the published key pairs and signatures for the requests applied. It also accepted the valid signatures and rejected the invalid ones. The simulation and board comparisons therefore agreed on the cryptographic outputs. Chapter 4 discusses the execution times of the respective implementations.

## Verification findings

The key generation tests connected the accepted seed to the expanded values, the matrix entries read by the transform and the encoded keys returned to the host. Reconstructing the public key from the transferred bytes also confirmed that its digest was the value stored in the secret key.

The signing tests followed the message through formatting, hashing and candidate generation. The controller discarded candidates in the expected order and released the accepted signature. Delaying the receiver changed the delivery time while preserving the signature and the sequence of attempts.

The verification tests established that the decision depended on the message as well as the supplied key and signature. Changing a signed message caused rejection, while changing only the interface representation of equivalent data preserved the decision. Together with the checks on shared memory, transfer timing and recovery, these results establish functional agreement for the exercised requests in simulation and for the published outputs returned by the board.

## References

[2] National Institute of Standards and Technology, “Module-Lattice-Based Digital Signature Standard,” FIPS 204, Aug. 2024. https://doi.org/10.6028/NIST.FIPS.204

[5] National Institute of Standards and Technology, “SHA-3 Standard: Permutation-Based Hash and Extendable-Output Functions,” FIPS 202, Aug. 2015. https://doi.org/10.6028/NIST.FIPS.202

[18] CRYSTALS team, CRYSTALS-Dilithium, reference and AVX2 implementations. Local reference directory, Git tree 91865ef1cd9d166effdbad6f0ba5f398e1b5103c. Upstream repository accessed 14 Dec. 2026. https://github.com/pq-crystals/dilithium

[40] National Institute of Standards and Technology, “ACVP-Server,” ML-DSA FIPS 204 JSON test vectors, revision 2972def23bf9, July 2026. https://github.com/usnistgov/ACVP-Server/tree/2972def23bf9f3680c2c531561ed9bdd0f1086ad/gen-val/json-files

[41] C. Celi, Ed., “ACVP ML-DSA JSON Specification,” Internet-Draft draft-celi-acvp-ml-dsa-01, Dec. 2026, Sec. 6.1.2, Tables 1 and 2. https://pages.nist.gov/ACVP/draft-celi-acvp-ml-dsa.html#section-6.1.2
