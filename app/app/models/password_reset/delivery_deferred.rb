# A reset mail that failed for a passing reason: the only failure the delivery job retries (spec 126 decision 8).
class PasswordReset::DeliveryDeferred < PasswordReset::DeliveryFailed
end
