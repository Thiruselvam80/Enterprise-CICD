from dataclasses import dataclass, field
from decimal import Decimal
import os


def _get_int(name: str, default: int) -> int:
    value = os.getenv(name)
    if value is None:
        return default
    try:
        return int(value)
    except ValueError:
        return default


def _get_decimal(name: str, default: str) -> Decimal:
    value = os.getenv(name, default)
    try:
        return Decimal(value)
    except Exception:
        return Decimal(default)


@dataclass(frozen=True)
class Settings:
    service_name: str = os.getenv("SERVICE_NAME", "payment-service")
    environment: str = os.getenv("ENVIRONMENT", "local")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    port: int = _get_int("PORT", 8001)
    payment_provider: str = os.getenv("PAYMENT_PROVIDER", "mock")
    payment_token: str = field(default_factory=lambda: os.getenv("PAYMENT_TOKEN", ""), repr=False)
    default_currency: str = os.getenv("DEFAULT_CURRENCY", "USD")
    max_authorization_amount: Decimal = _get_decimal("MAX_AUTHORIZATION_AMOUNT", "10000.00")

