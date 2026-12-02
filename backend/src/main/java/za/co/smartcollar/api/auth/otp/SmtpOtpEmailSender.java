package za.co.smartcollar.api.auth.otp;

import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.MailException;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.OtpPurpose;

@Component
public class SmtpOtpEmailSender implements OtpEmailSender {

	private final ObjectProvider<JavaMailSender> mailSenderProvider;
	private final String host;
	private final String username;
	private final String password;
	private final String sender;
	private final boolean smtpAuth;

	public SmtpOtpEmailSender(
			ObjectProvider<JavaMailSender> mailSenderProvider,
			@Value("${spring.mail.host:}") String host,
			@Value("${spring.mail.username:}") String username,
			@Value("${spring.mail.password:}") String password,
			@Value("${smartcollar.auth.otp.sender:}") String sender,
			@Value("${spring.mail.properties.mail.smtp.auth:true}") boolean smtpAuth) {
		this.mailSenderProvider = mailSenderProvider;
		this.host = host;
		this.username = username;
		this.password = password;
		this.sender = sender;
		this.smtpAuth = smtpAuth;
	}

	@Override
	public void requireConfigured() {
		if (!StringUtils.hasText(host) || !StringUtils.hasText(sender)
				|| (smtpAuth && (!StringUtils.hasText(username) || !StringUtils.hasText(password)))
				|| mailSenderProvider.getIfAvailable() == null) {
			throw new OtpConfigurationException(
					"Email delivery is unavailable; configure SMTP_HOST, SMTP_SENDER_EMAIL, SMTP_USERNAME and SMTP_PASSWORD");
		}
	}

	@Override
	public void sendCode(String recipient, OtpPurpose purpose, String code) {
		requireConfigured();
		String subject = purpose == OtpPurpose.LOGIN
				? "Your SmartCollar sign-in code"
				: "Your SmartCollar password recovery code";
		String action = purpose == OtpPurpose.LOGIN ? "sign in" : "reset your password";
		try {
			JavaMailSender mailSender = mailSenderProvider.getObject();
			MimeMessage message = mailSender.createMimeMessage();
			MimeMessageHelper helper = new MimeMessageHelper(message, false, "UTF-8");
			helper.setFrom(sender);
			helper.setTo(recipient);
			helper.setSubject(subject);
			helper.setText("Use this code to " + action + ": " + code
					+ "\n\nThis code expires shortly and can be used once.", false);
			mailSender.send(message);
		} catch (MailException | MessagingException exception) {
			throw new OtpDeliveryException();
		}
	}
}
