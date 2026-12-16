from sqlalchemy import Column, Integer, String, Boolean, DateTime, Enum
from sqlalchemy.sql import func
from sqlalchemy.orm import relationship
from app.database import Base
import enum

class SkinTypeEnum(str, enum.Enum):
    NORMAL = "normal"
    KERING = "kering"
    BERMINYAK = "berminyak"
    SENSITIF = "sensitif"

    @classmethod
    def _missing_(cls, value):
        if isinstance(value, str):
            val = value.strip().lower()
            for member in cls:
                if member.value == val:
                    return member
        return super()._missing_(value)


def _enum_values(enum_cls):
    """Simpan nilai enum (lowercase), bukan nama member (UPPERCASE)."""
    return [member.value for member in enum_cls]

class User(Base):
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    name = Column(String(100), nullable=False)
    email = Column(String(100), unique=True, index=True, nullable=False)
    hashed_password = Column(String(255), nullable=False)
    skin_type = Column(
        Enum(SkinTypeEnum, values_callable=_enum_values, name="skintypeenum"),
        nullable=True,
    )
    age_range = Column(String(10), nullable=True)
    biological_sex = Column(String(10), nullable=True)
    profile_completed = Column(Boolean, default=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
    
    # Relationships
    scans = relationship("Scan", back_populates="user")
    reviews = relationship("Review", back_populates="user")
    saved_products = relationship("SavedProduct", back_populates="user")