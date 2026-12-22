from dataclasses import dataclass
import os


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
    service_name: str = os.getenv("SERVICE_NAME", "frontend")
    environment: str = os.getenv("ENVIRONMENT", "local")
    log_level: str = os.getenv("LOG_LEVEL", "INFO")
    backend_api_url: str = os.getenv("BACKEND_API_URL", "http://backend-api:8000")
    port: int = _get_int("PORT", 5000)

