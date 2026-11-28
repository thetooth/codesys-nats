METHOD FB_Exit : BOOL
VAR_INPUT
    bInCopyCode : BOOL;
END_VAR
// IMPLEMENTATION
IF NOT bInCopyCode AND socketOpen THEN
    SysSocket.SysSockClose(socket);
    socketOpen := FALSE;
END_IF;
FB_Exit := TRUE;
