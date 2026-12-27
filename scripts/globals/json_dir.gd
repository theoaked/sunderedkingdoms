class_name JsonDir
extends RefCounted
## Soma os arquivos de uma pasta de dados (`data/items/*.json`…) ao banco
## principal, no mesmo formato. Chave repetida é erro: nenhuma frente
## substitui sem querer o que outra definiu.

static func merge_into(target: Dictionary, dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() != "json":
			continue
		var extra = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file)))
		if typeof(extra) != TYPE_DICTIONARY:
			push_error("%s/%s não é um JSON object válido" % [dir, file])
			continue
		for id: String in extra:
			if target.has(id):
				push_error("%s/%s repete o id %s" % [dir, file, id])
			else:
				target[id] = extra[id]
