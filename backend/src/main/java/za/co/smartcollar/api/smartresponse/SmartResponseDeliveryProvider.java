package za.co.smartcollar.api.smartresponse;

public interface SmartResponseDeliveryProvider {

	SmartResponseChannel channel();

	SmartResponseDeliveryResult deliver(SmartResponseDelivery delivery)
			throws SmartResponseProviderException;
}
