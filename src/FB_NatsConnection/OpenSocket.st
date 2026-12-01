METHOD PRIVATE OpenSocket
VAR
    endpoint : SysSocket.SOCKADDRESS;
    socketAddress : STRING;
    nonblocking : DINT := 1;
END_VAR
// IMPLEMENTATION
socketError := 0;
serverError := '';
IF (port = 0) OR NOT F_NatsSubject(inboxId, FALSE)
    OR (handshakeTimeout <= T#0MS) OR (heartbeatInterval <= T#0MS)
    OR (heartbeatTimeout <= T#0MS) THEN
    Disconnect(E_NatsError.InvalidConfiguration);
    RETURN;
END_IF;
endpoint.sin_family := SysSocket.SOCKET_AF_INET;
endpoint.sin_port := SysSocket.SysSockHtons(port);
// SysSockInetAddr takes a reference to a default-sized STRING.
socketAddress := address;
result := SysSocket.SysSockInetAddr(socketAddress, ADR(endpoint.sin_addr.ulAddr));
IF result <> 0 THEN
    socketError := result;
    Disconnect(E_NatsError.InvalidConfiguration);
    RETURN;
END_IF;
socket := SysSocket.SysSockCreate(SysSocket.SOCKET_AF_INET, SysSocket.SOCKET_STREAM,
                                  SysSocket.SOCKET_IPPROTO_TCP, ADR(result));
IF result <> 0 THEN
    socketError := result;
    Disconnect(E_NatsError.SocketError);
    RETURN;
END_IF;
socketOpen := TRUE;
result := SysSocket.SysSockIoctl(socket, SysSocket.SOCKET_FIONBIO, ADR(nonblocking));
IF result <> 0 THEN
    socketError := result;
    Disconnect(E_NatsError.SocketError);
    RETURN;
END_IF;
result := SysSocket.SysSockConnect(socket, ADR(endpoint), SIZEOF(endpoint));
CASE result OF
    0, 16#20D:
        state := 2;
    16#206, 16#A:
        state := 1;
ELSE
    socketError := result;
    Disconnect(E_NatsError.SocketError);
END_CASE;
