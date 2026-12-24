from dataclasses import dataclass, field
import os


def _get_bool(name: str, default: bool) -> bool:
    value = os.getenv(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def _get_int(name: str, default: int) -> int:
    value = os.getenv(name)
    if value is None:
        return default
    try:
        return int(value)
    except ValueError:
        return default


@dataclass(frozen=True)
class Settings:
    service_name: str = os.getenv("SERVICE_NAME", "backend-api")
    environment: str = os.getenv("ENVIRONMENT", "local")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    port: int = _get_int("PORT", 8000)
    payment_service_url: str = os.getenv("PAYMENT_SERVICE_URL", "http://payment-service:8001")
    payment_service_required: bool = _get_bool("PAYMENT_SERVICE_REQUIRED", False)
    payment_token: str = field(default_factory=lambda: os.getenv("PAYMENT_TOKEN", ""), repr=False)
    request_timeout_seconds: int = _get_int("REQUEST_TIMEOUT_SECONDS", 5)

