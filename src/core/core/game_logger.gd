extends RefCounted
class_name GameLogger
enum Level { DEBUG, INFO, WARNING, ERROR }
var minimum_level := Level.INFO
var entries: Array[Dictionary] = []
var max_entries := 2000
func log_message(category: String, message: String, level := Level.INFO, context: Dictionary = {}) -> void:
    if level < minimum_level: return
    var entry := {"utc":Time.get_datetime_string_from_system(true),"level":level,"category":category,"message":message,"context":context}
    entries.append(entry)
    if entries.size() > max_entries: entries.pop_front()
    print("[%s][%s] %s" % [Level.keys()[level],category,message])
func export_json(path := "user://diagnostics_log.json") -> void:
    var file := FileAccess.open(path,FileAccess.WRITE)
    if file != null: file.store_string(JSON.stringify(entries,"  "))
