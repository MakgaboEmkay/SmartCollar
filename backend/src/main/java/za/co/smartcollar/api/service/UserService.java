package za.co.smartcollar.api.service;

import java.util.Optional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import za.co.smartcollar.api.entity.User;
import za.co.smartcollar.api.repository.UserRepository;
import za.co.smartcollar.api.service.exception.ResourceConflictException;
import za.co.smartcollar.api.service.exception.ResourceNotFoundException;

@Service
public class UserService {

	private final UserRepository userRepository;

	public UserService(UserRepository userRepository) {
		this.userRepository = userRepository;
	}

	@Transactional
	public User createUser(String email, String passwordHash, String fullName) {
		return createUser(email, passwordHash, fullName, null);
	}

	@Transactional
	public User createUser(String email, String passwordHash, String fullName, String phoneNumber) {
		validateRequiredText(email, "Email");
		validateRequiredText(passwordHash, "Password hash");
		validateRequiredText(fullName, "Full name");
		if (email.length() > 254 || passwordHash.length() > 255 || fullName.length() > 150
				|| (phoneNumber != null && phoneNumber.length() > 32)) {
			throw new IllegalArgumentException("User field exceeds the database column length");
		}
		if (userRepository.findByEmail(email).isPresent()) {
			throw new ResourceConflictException("A user with this email already exists");
		}
		User user = new User(email, passwordHash, fullName);
		user.setPhoneNumber(phoneNumber);
		return userRepository.save(user);
	}

	@Transactional(readOnly = true)
	public Optional<User> findById(Long userId) {
		return userRepository.findById(userId);
	}

	@Transactional(readOnly = true)
	public Optional<User> findByEmail(String email) {
		return userRepository.findByEmail(email);
	}

	@Transactional
	public User updateProfile(Long userId, String fullName, String phoneNumber) {
		validateRequiredText(fullName, "Full name");
		if (fullName.length() > 150 || (phoneNumber != null && phoneNumber.length() > 32)) {
			throw new IllegalArgumentException("User field exceeds the database column length");
		}
		User user = userRepository.findById(userId)
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
		user.setFullName(fullName);
		user.setPhoneNumber(phoneNumber);
		return userRepository.save(user);
	}

	@Transactional
	public User updatePasswordHash(Long userId, String passwordHash) {
		validateRequiredText(passwordHash, "Password hash");
		if (passwordHash.length() > 255) {
			throw new IllegalArgumentException("Password hash exceeds the database column length");
		}
		User user = userRepository.findByIdForUpdate(userId)
				.orElseThrow(() -> new ResourceNotFoundException("User not found"));
		user.setPasswordHash(passwordHash);
		return userRepository.save(user);
	}

	private void validateRequiredText(String value, String fieldName) {
		if (!StringUtils.hasText(value)) {
			throw new IllegalArgumentException(fieldName + " must not be blank");
		}
	}
}
