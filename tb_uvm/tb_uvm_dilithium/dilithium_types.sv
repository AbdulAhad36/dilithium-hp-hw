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
  SIGN_REJECTION
} event_e;
function automatic byte unsigned octet(string s, int i);
  bit [7:0] v;
  if (s == "-" || i < 0 || 2 * i + 1 >= s.len()) return 0;
  if ($sscanf(s.substr(2 * i, 2 * i + 1), "%h", v) != 1) $fatal(1, "Invalid hex fixture");
  return v;
endfunction

function automatic bit keygen_fork_test(string id);
  return id inside {"KG-P04", "KG-P05", "KG-P06"};
endfunction

function automatic bit sign_rejection_test(string id);
  return id inside {"SG-R02", "SG-R03"};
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


