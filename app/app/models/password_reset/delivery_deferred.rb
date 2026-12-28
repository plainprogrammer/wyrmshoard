# A mail that failed for a passing reason: the only failure the delivery jobs, a reset's and a confirmation's, retry
# (spec 126 decision 8, spec 175).
class PasswordReset::DeliveryDeferred < PasswordReset::DeliveryFailed
end
