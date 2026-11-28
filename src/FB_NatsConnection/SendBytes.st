METHOD PRIVATE SendBytes
VAR
    count : __XINT;
END_VAR
// IMPLEMENTATION
IF txStart = txEnd THEN RETURN; END_IF;
result := 0;
count := SysSocket.SysSockSend(socket, ADR(pending[txStart]), MIN(txEnd - txStart, 4096), 0, ADR(result));
IF count > 0 THEN
    txStart := txStart + TO_DINT(count);
    IF txStart = txEnd THEN
        txStart := 0;
        txEnd := 0;
    END_IF;
ELSIF result <> 16#206 THEN
    socketError := result;
    Disconnect(E_NatsError.SocketError);
END_IF;
