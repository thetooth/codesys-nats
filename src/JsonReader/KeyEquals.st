METHOD KeyEquals : BOOL
VAR_INPUT
    key : STRING(120);
END_VAR
// IMPLEMENTATION
KeyEquals := (kind = 115) AND (tokenLength = Standard.LEN(key)) AND (token = key);
