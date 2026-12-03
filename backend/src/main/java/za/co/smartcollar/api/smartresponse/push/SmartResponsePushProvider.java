package za.co.smartcollar.api.smartresponse.push;

public interface SmartResponsePushProvider {

	FcmPushResult send(FcmPushMessage message, FcmPlatform platform, String fid);
}
