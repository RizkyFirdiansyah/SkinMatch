from sqlalchemy.dialects.mysql import dialect

from app.models.user import SkinTypeEnum, User


def test_mysql_enum_loads_lowercase_skin_type_from_database():
    enum_type = User.__table__.c.skin_type.type
    result_processor = enum_type.result_processor(dialect(), None)

    assert result_processor("kering") is SkinTypeEnum.KERING


def test_mysql_enum_persists_lowercase_skin_type_value():
    enum_type = User.__table__.c.skin_type.type
    bind_processor = enum_type.bind_processor(dialect())

    assert bind_processor(SkinTypeEnum.KERING) == "kering"
