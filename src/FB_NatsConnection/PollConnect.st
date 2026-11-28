METHOD PRIVATE PollConnect
VAR
    writable : SysSocket.SOCKET_FD_SET;
    exceptional : SysSocket.SOCKET_FD_SET;
    waitTime : SysSocket.SOCKET_TIMEVAL;
    readyCount : DINT;
    optionResult : DINT;
    optionSize : DINT;
END_VAR
// IMPLEMENTATION
SysSocket.SysSockFdInit(socket, writable);
SysSocket.SysSockFdInit(socket, exceptional);
waitTime.tv_sec := 0;
waitTime.tv_usec := 0;
result := SysSocket.SysSockSelect(SysSocket.SOCKET_FD_SETSIZE, 0, ADR(writable),
                                  ADR(exceptional), ADR(waitTime), ADR(readyCount));
IF result = 16#20A THEN RETURN; END_IF;
IF result = 0 THEN
    IF readyCount = 0 THEN RETURN; END_IF;
    optionSize := SIZEOF(optionResult);
    result := SysSocket.SysSockGetOption(socket, SysSocket.SOCKET_SOL, SysSocket.SOCKET_SO_ERROR,
                                         ADR(optionResult), ADR(optionSize));
    IF (result = 0) AND (optionResult = 0) AND SysSocket.SysSockFdIsset(socket, writable) THEN
        state := 2;
        RETURN;
    END_IF;
    IF result = 0 THEN result := DINT_TO_UDINT(optionResult); END_IF;
END_IF;
socketError := result;
Disconnect(E_NatsError.SocketError);
