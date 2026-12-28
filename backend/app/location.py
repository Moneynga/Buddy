from pydantic import BaseModel, ConfigDict, Field


class AreaUpdate(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    location: str = Field(min_length=2, max_length=120)


class Spot(BaseModel):
    lat: float = Field(ge=-90, le=90, allow_inf_nan=False)
    lng: float = Field(ge=-180, le=180, allow_inf_nan=False)


def update_area(user, location: str) -> None:
    if user.location.casefold() != location.casefold():
        # Coordinates from the previous area should not affect nearby results.
        user.lat = user.lng = None
    user.location = location


def update_coordinates(user, spot: Spot) -> None:
    user.lat, user.lng = round(spot.lat, 3), round(spot.lng, 3)
