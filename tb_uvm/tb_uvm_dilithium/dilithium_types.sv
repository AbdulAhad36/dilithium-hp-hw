// Package-local event types and fixture byte helpers.
typedef enum {
  START,
  INPUT_SIGN,
  INPUT_VERIFY,
  KEY_WORD,
  SIG_WORD,
  DONE,
  RESET,
  RETIRED,
  SEED_COMMAND,
  SEED_ABSORB,
  SEED_OUTPUT,
  SEED_STORED,
  KG_T1_WRITE,
  KG_T1_READ,
  KG_ADD_INPUT,
  KG_ADD_RESULT,
  KG_PRE_WORD,
  KG_MATRIX_WORD,
  KG_HASH_WORD,
  SIGN_MU,
  SIGN_MU_WORD,
  VERIFY_MU,
  SIGN_DRAIN_WORD,
  SIGN_DRAIN_DONE,
  SIGN_REJECTION,
  ARITH_WORD
} event_e;
function automatic byte unsigned octet(string s, int i);
  bit [7:0] v;
  if (s == "-" || i < 0 || 2 * i + 1 >= s.len()) return 0;
  if ($sscanf(s.substr(2 * i, 2 * i + 1), "%h", v) != 1) $fatal(1, "Invalid hex fixture");
  return v;
endfunction

function automatic bit sign_truncation_test(string id);
  return id inside {"SG-I09", "SG-Z03"};
endfunction

function automatic bit keygen_reset_test(string id);
  return id inside {"KG-R03", "KG-R04"};
endfunction

function automatic bit keygen_fork_test(string id);
  return id inside {"KG-P04", "KG-P05", "KG-P06"};
endfunction

function automatic bit sign_rejection_test(string id);
  return id inside {"SG-C03", "SG-C10", "SG-C12", "SG-C14", "SG-I08", "SG-I09", "SG-P01", "SG-P04", "SG-P06", "SG-P07", "SG-C15", "SG-R01", "SG-R02", "SG-R03", "SG-A05", "SG-A06", "SG-A09"};
endfunction

function automatic bit sign_mu_test(string id);
  return id inside {"SG-C06", "SG-C10", "SG-C11", "SG-C14"};
endfunction

// VF-C02 / VF-C09 / VF-C12: These suites compare the full Verify message digest.
function automatic bit verify_mu_test(string id);
  return id inside {"VF-C02", "VF-C09", "VF-C12"};
endfunction

function automatic int sign_framing_variants(string suite);
  case (suite)
    "SG-I04": return 7;
    "SG-I05": return 19;
    "SG-I06": return 25;
    "SG-I07": return 4;
    default: return 0;
  endcase
endfunction

function automatic int arithmetic_streams(string id);
  if (id == "SG-A06") return 4;
  if (id inside {"SG-A09", "VF-A02"}) return 3;
  return 0;
endfunction

function automatic bit sign_verify_level_test(string id);
  return id inside {"SG-C03", "SG-C04", "SG-C10", "SG-C14", "SG-I08", "SG-I09", "SG-P01", "SG-P04", "SG-P06", "SG-P07", "SG-C15", "SG-R01", "SG-A05", "SG-A06", "SG-A09", "VF-A02"};
endfunction

// SG-I09: Stop after entering the key decoder or after the first message word.
function automatic int sign_truncated_words(int frame_number);
  return frame_number == 0 ? 19 : 1;
endfunction

// SG-P04: Select the words around the packed signature boundaries.
function automatic bit stall_signature_word(int level, int word, int siglen);
  int ctilde_words = level == 0 ? 4 : level == 1 ? 6 : 8;
  int z_words = (level == 0 ? 4 : level == 1 ? 5 : 7) * (level == 0 ? 72 : 80);
  int hint_start = ctilde_words + z_words;
  int hint_count_word = hint_start + (level == 0 ? 80 : level == 1 ? 55 : 75) / 8;
  return word inside {0, ctilde_words - 1, ctilde_words, ctilde_words + z_words / 2,
                      hint_start - 1, hint_start, hint_count_word, (siglen - 1) / 8};
endfunction
function automatic int size_bytes(string s);
  return s == "-" ? 0 : s.len() / 2;
endfunction

// KG-P08: Expected word counts for the published encoded key sizes.
function automatic int keygen_key_words(int level, bit secret);
  case (level)
    0: return secret ? 320 : 164;
    1: return secret ? 504 : 244;
    2: return secret ? 612 : 324;
    default: return 0;
  endcase
endfunction


