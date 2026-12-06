from ..config import get_settings
from .base import BoxProvider, BoxState
from .fake import FakeProvider


def get_provider() -> BoxProvider:
    s = get_settings()
    if s.provider == "sprites":
        from .sprites import SpritesProvider

        if not s.sprites_token:
            raise RuntimeError("SCHLEP_SPRITES_TOKEN is not set")
        return SpritesProvider(s.sprites_token, s.sprites_api)
    return _fake


_fake = FakeProvider()

__all__ = ["BoxProvider", "BoxState", "FakeProvider", "get_provider"]
