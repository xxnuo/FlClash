package com.follow.clash.service.hportal;

import com.follow.clash.service.hportal.IHportalCallback;

interface IHportalService {
    boolean isAvailable();
    String start(String configJson);
    boolean stop();
    String getState();
    boolean dispatchNetworkChanged();
    String callShellApi(String method, String reqJson, int timeoutMs);
    String subscribeStream(String method, String reqJson);
    boolean cancelStream(String streamId);
    boolean resolveEvent(String eventId, String resultJson);
    boolean rejectEvent(String eventId, String errJson);
    void setCallback(IHportalCallback callback);
}
