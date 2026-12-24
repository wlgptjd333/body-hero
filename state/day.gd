extends RefCounted
## 날짜 키 "YYYY-MM-DD". PC의 현지 시각을 쓴다(UTC를 쓰면 한국에서 오전 9시에 하루가 바뀐다).


static func today() -> String:
	return ago(0)


static func ago(days: int) -> String:
	var local := int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_date_string_from_unix_time(local - days * 86400)
