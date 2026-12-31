extends StaticBody3D

var shop_owner: Node
var customer_name: String = "Луна"
var fur_color: Color = Color(0.88, 0.73, 0.56)
var preferred_recipe_id: String = "plush_cat"
var preferred_recipe_name: String = "Вязаный котик"
var required_quality: String = "Отличное"
var personality_name: String = "Мечтатель"
var visit_number: int = 1
var idle_time: float = 0.0
var wander_target: Vector3 = Vector3(-1.45, 0.0, 16.0)
var wander_pause: float = 0.0
var walk_speed: float = 0.72
var showcase_visit_cooldown: float = 12.0
var walking_to_showcase: bool = false
var _delivery_reaction_active: bool = false
var _delivery_reaction_elapsed: float = 0.0
var _showcase_inspecting: bool = false
var _showcase_inspection_time: float = 0.0
var _showcase_look_target: Vector3 = Vector3.ZERO
var _showcase_focus_is_toy: bool = false
var _current_speed: float = 0.0
var _gait_phase: float = 0.0
var _body_home_position: Vector3 = Vector3(0.0, 0.36, 0.04)
var _body_home_rotation: Vector3 = Vector3.ZERO
var _tail_home_rotation: Vector3 = Vector3.ZERO
var _ear_home_rotations: Dictionary = {}
var _eye_home_positions: Dictionary = {}
var _eye_home_scales: Dictionary = {}
var _brow_home_rotations: Dictionary = {}
var _brow_home_positions: Dictionary = {}
var _mouth_home_rotations: Dictionary = {}
var _mouth_home_positions: Dictionary = {}
var _emotion: String = "curious"
var _emotion_time_left: float = 0.0
var _emotion_mark: Label3D
var _timeout_reaction_active: bool = false
var _timeout_reaction_elapsed: float = 0.0
var _delivery_reaction_duration: float = 1.15
var _showcase_focus_quality: String = ""
var _personality_action: String = ""
var _personality_action_elapsed: float = 0.0
var _personality_action_duration: float = 0.0
var _personality_action_cooldown: float = 0.0
var _personality_scan_timer: float = 0.0
var _personality_scan_index: int = 0
var _dialogue_label: Label3D
var _dialogue_time_left: float = 0.0
var _cat_step_timer: float = 0.24
var _cat_idle_sound_timer: float = 10.0
const ARRIVAL_GREETING_DURATION: float = 5.0
const DELIVERY_REACTION_DURATION: float = 1.15
const TIMEOUT_REACTION_DURATION: float = 1.35
const SHOWCASE_INSPECTION_MIN: float = 4.5
const SHOWCASE_INSPECTION_MAX: float = 7.0


func _ready() -> void:
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		_body_home_position = body.position
		_body_home_rotation = body.rotation
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		_tail_home_rotation = tail.rotation
	for ear_name in ["CatEarLeft", "CatEarRight"]:
		var ear := get_node_or_null(ear_name) as Node3D
		if ear != null:
			_ear_home_rotations[ear_name] = ear.rotation
	for eye_name in ["CatEye", "CatEyeRight", "CatEyeGlint", "CatEyeGlintRight"]:
		var eye := get_node_or_null(eye_name) as Node3D
		if eye != null:
			_eye_home_positions[eye_name] = eye.position
			_eye_home_scales[eye_name] = eye.scale
	for brow_name in ["CatBrowLeft", "CatBrowRight"]:
		var brow := get_node_or_null(brow_name) as Node3D
		if brow != null:
			_brow_home_rotations[brow_name] = brow.rotation
			_brow_home_positions[brow_name] = brow.position
	for mouth_name in ["CatMouth", "CatMouthRight"]:
		var mouth := get_node_or_null(mouth_name) as Node3D
		if mouth != null:
			_mouth_home_rotations[mouth_name] = mouth.rotation
			_mouth_home_positions[mouth_name] = mouth.position
	_emotion_mark = Label3D.new()
	_emotion_mark.name = "CatEmotionMark"
	_emotion_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_emotion_mark.position = Vector3(0.0, 1.88, 0.03)
	_emotion_mark.font_size = 30
	_emotion_mark.outline_size = 5
	_emotion_mark.outline_modulate = Color(0.20, 0.14, 0.16)
	add_child(_emotion_mark)
	_dialogue_label = get_node_or_null("CustomerGreeting") as Label3D
	if _dialogue_label != null:
		_dialogue_label.text = get_greeting_line()
		_dialogue_label.visible = true
		_dialogue_time_left = ARRIVAL_GREETING_DURATION
	set_emotion("curious", 2.8)
	AudioManager.play_3d("cat_meow", global_position, "Cats", -9.0)


func configure(owner: Node, display_name: String, color: Color, recipe_id: String = "plush_cat", recipe_name: String = "Вязаный котик", quality: String = "Отличное", personality: String = "Мечтатель", visit: int = 1) -> void:
	shop_owner = owner
	customer_name = display_name
	fur_color = color
	preferred_recipe_id = recipe_id
	preferred_recipe_name = recipe_name
	required_quality = quality
	personality_name = personality
	visit_number = maxi(1, visit)
	wander_target = Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(15.0, 36.0))
	showcase_visit_cooldown = randf_range(9.0, 16.0)
	walking_to_showcase = false
	_showcase_inspecting = false
	_current_speed = 0.0
	_personality_action = ""
	_personality_action_elapsed = 0.0
	_personality_action_duration = 0.0
	_personality_action_cooldown = randf_range(4.0, 7.0)
	_personality_scan_timer = 0.0
	_personality_scan_index = 0
	match personality_name:
		"Весельчак":
			walk_speed = 0.82
		"Практик":
			walk_speed = 0.68
		"Мечтатель":
			walk_speed = 0.70
		_:
			walk_speed = 0.75


func get_order_description() -> String:
	var return_note := ", повторный визит" if visit_number > 1 else ""
	return "%s — качество не ниже «%s» (%s%s)" % [preferred_recipe_name, required_quality, personality_name, return_note]


func get_greeting_line() -> String:
	if visit_number > 1:
		match personality_name:
			"Мечтатель":
				return "Снова здесь! Я уже мечтал вернуться."
			"Коллекционер":
				return "Я вернулся! Покажешь новинки?"
			"Практик":
				return "Здравствуйте снова. У меня новый заказ."
			"Перфекционист":
				return "Я снова здесь. Проверим качество?"
			"Весельчак":
				return "Мяу! Второй раунд веселья!"
			"Модница":
				return "Я опять у тебя! Что сегодня в моде?"
	match personality_name:
		"Мечтатель":
			return "Привет! Здесь так уютно, почти как в мечте."
		"Коллекционер":
			return "Привет! Что новенького появилось?"
		"Практик":
			return "Здравствуйте! Я ценю прочные вещи."
		"Перфекционист":
			return "Привет. Сегодня проверим каждую петельку!"
		"Весельчак":
			return "Мяу! Я готов к сюрпризу!"
		"Модница":
			return "Привет! Подберём что-нибудь стильное?"
		_:
			return "Привет! Я пришёл за игрушкой."


func get_story_rumor_line() -> String:
	match personality_name:
		"Мечтатель":
			return "Мне снилось, будто среди горы пряжи мелькнуло золотое сияние. На старой бирке рядом была нарисована маленькая звезда."
		"Коллекционер":
			return "В моём каталоге есть рисунок редкого мотка с крошечной звёздочкой на бумажной бирке. Такой клубок когда-то хранили в этой мастерской."
		"Практик":
			return "Я слышал, что особый моток пометили номером семнадцать. Его положили рядом с самой старой партией пряжи в ангаре."
		"Перфекционист":
			return "Говорят, золотую нить намотали очень аккуратно, тремя ровными витками вокруг бирки. Ищи не блеск, а необычную метку."
		"Весельчак":
			return "Старые коты шутили: золотой клубок так хорошо спрятан, что его сначала принимают за обычный жёлтый моток!"
		"Модница":
			return "Из золотой нити когда-то собирались связать праздничный свитер. На выкройке остался узор в виде маленькой звезды."
	return "Я слышал только, что золотая нить где-то рядом с большой горой пряжи."


func get_conversation_line(topic: String, item_name: String = "", item_quality: String = "", required_quality: String = "") -> String:
	match topic:
		"empty_hands":
			match personality_name:
				"Мечтатель":
					return "Сначала возьми игрушку со стола — хочу увидеть твою работу!"
				"Коллекционер":
					return "Сначала возьми игрушку со стола: коллекции нужен новый экземпляр!"
				"Практик":
					return "Сначала возьми готовую игрушку со стола, и я проверю заказ."
				"Перфекционист":
					return "Сначала возьми изделие со стола — без него петли не рассмотреть."
				"Весельчак":
					return "А где сюрприз? Сначала возьми игрушку со стола!"
				"Модница":
					return "Покажи свою работу! Сначала возьми игрушку со стола."
		"wrong_item":
			match personality_name:
				"Мечтатель":
					return "Это не та мечта, но у тебя в руках «%s». Мой заказ другой." % item_name
				"Коллекционер":
					return "Любопытная находка, но у тебя в руках «%s», а я заказал другое." % item_name
				"Практик":
					return "Это не мой заказ, но у тебя в руках «%s». Проверь название." % item_name
				"Перфекционист":
					return "Работа интересная, но у тебя в руках «%s», а нужна другая модель." % item_name
				"Весельчак":
					return "Ха, сюрприз, но у тебя в руках «%s», а я ждал другое." % item_name
				"Модница":
					return "Симпатично, но у тебя в руках «%s» — это не мой заказ." % item_name
		"low_quality":
			match personality_name:
				"Мечтатель":
					return "Почти волшебно! Сейчас качество «%s», а нужно не ниже «%s»." % [item_quality, required_quality]
				"Коллекционер":
					return "Для моей коллекции нужно качество не ниже «%s», а сейчас «%s»." % [required_quality, item_quality]
				"Практик":
					return "Пока качество «%s». По заказу нужно не ниже «%s»." % [item_quality, required_quality]
				"Перфекционист":
					return "Я заметил недочёты: качество «%s», требуется не ниже «%s»." % [item_quality, required_quality]
				"Весельчак":
					return "Мне нравится, но качество «%s», а надо не ниже «%s»!" % [item_quality, required_quality]
				"Модница":
					return "Почти подходит! Нужно качество не ниже «%s», сейчас «%s»." % [required_quality, item_quality]
	return "Спасибо! Давай ещё раз посмотрим на заказ."


func get_delivery_line(quality: String, item_name: String) -> String:
	var lines_by_personality: Dictionary = {
		"Мечтатель": {
			"Идеальное": "«%s» словно сошла со страницы моей мечты!",
			"Отличное": "Какая чудесная работа — «%s»!",
			"Хорошее": "«%s» получилась очень уютной.",
			"Простое": "Какой милый подарок — «%s»!"
		},
		"Коллекционер": {
			"Идеальное": "«%s» станет жемчужиной моей коллекции!",
			"Отличное": "Превосходный экземпляр — «%s»!",
			"Хорошее": "Добавлю «%s» к своим сокровищам.",
			"Простое": "Новая находка для коллекции — «%s»!"
		},
		"Практик": {
			"Идеальное": "«%s» сделана на совесть. Вот это качество!",
			"Отличное": "Аккуратная работа — «%s»!",
			"Хорошее": "«%s» выглядит надёжно и удобно.",
			"Простое": "Простая, но полезная вещь — «%s»."
		},
		"Перфекционист": {
			"Идеальное": "Ни одной лишней петли — «%s» безупречна!",
			"Отличное": "Очень ровная работа — «%s»!",
			"Хорошее": "Петли хорошие. «%s» принимается!",
			"Простое": "Есть что улучшить, но «%s» мне нравится."
		},
		"Весельчак": {
			"Идеальное": "Ура! «%s» — настоящий праздник!",
			"Отличное": "Ха! От «%s» невозможно не улыбнуться!",
			"Хорошее": "«%s» уже подняла мне настроение!",
			"Простое": "Мяу! «%s» теперь мой любимчик!"
		},
		"Модница": {
			"Идеальное": "Великолепно! «%s» — настоящая звезда!",
			"Отличное": "«%s» отлично подходит к моему образу!",
			"Хорошее": "«%s» — очень милый аксессуар!",
			"Простое": "Даже простая «%s» выглядит очаровательно!"
		}
	}
	var personality_lines: Dictionary = lines_by_personality.get(personality_name, {})
	var template := str(personality_lines.get(quality, "Спасибо за «%s»!"))
	return template % item_name


func say_dialogue_line(line: String, duration: float = 3.5, emotion_name: String = "curious") -> void:
	if _dialogue_label != null and is_instance_valid(_dialogue_label):
		_dialogue_label.text = line
		_dialogue_label.visible = true
	_dialogue_time_left = maxf(0.0, duration)
	AudioManager.play_3d("cat_chat", global_position, "Cats", -11.0)
	_clear_personality_action()
	wander_pause = maxf(wander_pause, minf(maxf(0.0, duration), 1.25))
	set_emotion(emotion_name, duration)


func dismiss_dialogue_line() -> void:
	_dialogue_time_left = 0.0
	if _dialogue_label != null and is_instance_valid(_dialogue_label):
		_dialogue_label.visible = false
	_refresh_emotion_mark()


func get_interaction_text() -> String:
	if shop_owner != null and is_instance_valid(shop_owner) and shop_owner.has_method("get_customer_interaction_text"):
		return str(shop_owner.call("get_customer_interaction_text", self))
	return "ПКМ — заказ: %s" % get_order_description()


func interact() -> String:
	if shop_owner == null or not is_instance_valid(shop_owner):
		return "Котик пока просто осматривается."
	if shop_owner.has_method("sell_toy_to_customer"):
		return str(shop_owner.call("sell_toy_to_customer", self))
	return "Покупатель пока не готов к покупке."


func set_emotion(emotion_name: String, duration: float = 0.0) -> void:
	var allowed_emotions := ["neutral", "curious", "happy", "excited", "amazed", "impatient", "disappointed", "surprised", "content"]
	if not allowed_emotions.has(emotion_name):
		return
	if emotion_name == "impatient" and not _personality_action.is_empty():
		_clear_personality_action()
	_emotion = emotion_name
	_emotion_time_left = maxf(0.0, duration)
	_refresh_emotion_mark()


func get_emotion() -> String:
	return _emotion


func get_emotion_mark_text() -> String:
	return _emotion_mark.text if _emotion_mark != null else ""


func get_personality_behavior_name() -> String:
	match personality_name:
		"Мечтатель":
			return "Мечтатель — задумывается и любуется"
		"Коллекционер":
			return "Коллекционер — рассматривает разные игрушки"
		"Практик":
			return "Практик — спокойно проверяет заказ"
		"Перфекционист":
			return "Перфекционист — изучает детали и петли"
		"Весельчак":
			return "Весельчак — подпрыгивает и играет"
		"Модница":
			return "Модница — позирует и любуется витриной"
		_:
			return "Обычный посетитель"


func get_personality_idle_action() -> String:
	match personality_name:
		"Мечтатель":
			return "daydream"
		"Коллекционер":
			return "scan_surroundings"
		"Практик":
			return "check_order"
		"Перфекционист":
			return "inspect_paws"
		"Весельчак":
			return "playful_hop"
		"Модница":
			return "pose"
		_:
			return "look_around"


func get_personality_action_name() -> String:
	return _personality_action


func is_inspecting_details() -> bool:
	return _personality_action == "inspect_details" or _personality_action == "inspect_paws"


func _start_personality_action(action_name: String, duration: float, pause_customer: bool = true) -> void:
	_personality_action = action_name
	_personality_action_elapsed = 0.0
	_personality_action_duration = maxf(0.1, duration)
	_personality_scan_timer = 0.0
	if pause_customer:
		wander_pause = maxf(wander_pause, _personality_action_duration)


func _clear_personality_action() -> void:
	_personality_action = ""
	_personality_action_elapsed = 0.0
	_personality_action_duration = 0.0
	_personality_scan_timer = 0.0


func _tick_personality_behavior(delta: float) -> void:
	_personality_action_cooldown = maxf(0.0, _personality_action_cooldown - delta)
	if not _personality_action.is_empty():
		_personality_action_elapsed += delta
		if _personality_action == "browse_collection":
			_personality_scan_timer += delta
			if _personality_scan_timer >= 1.65 and _showcase_inspecting:
				_personality_scan_timer = 0.0
				_personality_scan_index += 1
				_showcase_look_target = _find_showcase_look_target()
				if _showcase_focus_quality == "Идеальное":
					set_emotion("amazed", 1.35)
				elif _showcase_focus_quality == "Отличное":
					set_emotion("surprised", 1.1)
		if _personality_action_elapsed >= _personality_action_duration and not _showcase_inspecting:
			_clear_personality_action()
			_personality_action_cooldown = randf_range(5.5, 8.5)
	if _showcase_inspecting or not _personality_action.is_empty() or _emotion == "impatient":
		return
	if _personality_action_cooldown > 0.0 or _current_speed > 0.10 or wander_pause < 0.20:
		return
	_start_personality_action(get_personality_idle_action(), 1.35 if personality_name == "Практик" else 1.7, true)


func _refresh_emotion_mark() -> void:
	if _emotion_mark == null or not is_instance_valid(_emotion_mark):
		return
	var mark := ""
	var mark_color := Color(1.0, 0.94, 0.84)
	match _emotion:
		"curious":
			mark = "?"
			mark_color = Color(1.0, 0.91, 0.57)
		"happy":
			mark = ":)"
			mark_color = Color(1.0, 0.66, 0.73)
		"excited":
			mark = "!!"
			mark_color = Color(1.0, 0.79, 0.37)
		"amazed":
			mark = "★"
			mark_color = Color(1.0, 0.82, 0.35)
		"impatient":
			mark = "..."
			mark_color = Color(1.0, 0.52, 0.42)
		"disappointed":
			mark = ":("
			mark_color = Color(0.69, 0.77, 0.91)
		"surprised":
			mark = "!"
			mark_color = Color(1.0, 0.84, 0.50)
		"content":
			mark = "~"
			mark_color = Color(0.78, 0.88, 0.75)
	_emotion_mark.text = mark
	_emotion_mark.modulate = mark_color
	_emotion_mark.visible = not mark.is_empty() and _dialogue_time_left <= 0.0


func play_delivery_reaction(quality: String = "Хорошее") -> void:
	_delivery_reaction_active = true
	_delivery_reaction_elapsed = 0.0
	_delivery_reaction_duration = 1.45 if quality == "Идеальное" else DELIVERY_REACTION_DURATION
	wander_pause = _delivery_reaction_duration
	_showcase_inspecting = false
	_clear_personality_action()
	var final_emotion := "content"
	match quality:
		"Идеальное":
			final_emotion = "amazed"
		"Отличное":
			final_emotion = "excited"
		"Хорошее":
			final_emotion = "happy"
		"Простое":
			final_emotion = "content"
		_:
			final_emotion = "happy"
	set_emotion(final_emotion)


func is_delivery_reaction_active() -> bool:
	return _delivery_reaction_active


func play_timeout_reaction() -> void:
	dismiss_dialogue_line()
	_timeout_reaction_active = true
	_timeout_reaction_elapsed = 0.0
	_delivery_reaction_active = false
	_showcase_inspecting = false
	_clear_personality_action()
	_current_speed = 0.0
	set_emotion("disappointed", TIMEOUT_REACTION_DURATION)


func is_timeout_reaction_active() -> bool:
	return _timeout_reaction_active


func is_showcase_inspecting() -> bool:
	return _showcase_inspecting


func is_walking() -> bool:
	return _current_speed > 0.06


func get_gait_weight() -> float:
	return clampf(_current_speed / maxf(walk_speed, 0.01), 0.0, 1.0)


func get_showcase_look_target() -> Vector3:
	return _showcase_look_target


func get_showcase_focus_quality() -> String:
	return _showcase_focus_quality


func is_showcase_focused_on_toy() -> bool:
	return _showcase_focus_is_toy


func _has_showcase_toys() -> bool:
	if shop_owner == null or not is_instance_valid(shop_owner) or not bool(shop_owner.get("has_showcase")):
		return false
	var toys: Variant = shop_owner.get("crafted_toys")
	return toys is Array and not toys.is_empty()


func _find_showcase_look_target() -> Vector3:
	_showcase_focus_is_toy = false
	_showcase_focus_quality = ""
	if shop_owner != null and is_instance_valid(shop_owner):
		var toys: Variant = shop_owner.get("crafted_toys")
		if toys is Array:
			var display_candidates: Array[Dictionary] = []
			for toy_data in toys:
				if not (toy_data is Dictionary):
					continue
				var visual_id := str(toy_data.get("visual_id", ""))
				if not visual_id.is_empty() and shop_owner.has_method("_get_toy_display_position"):
					var toy_position: Variant = shop_owner.call("_get_toy_display_position", visual_id)
					if toy_position is Vector3:
						display_candidates.append({
							"position": toy_position + Vector3(0.0, 0.20, 0.0),
							"quality": str(toy_data.get("quality", ""))
						})
			if not display_candidates.is_empty():
				var focus_index := 0
				if personality_name == "Коллекционер":
					focus_index = posmod(_personality_scan_index, display_candidates.size())
				var selected_toy: Dictionary = display_candidates[focus_index]
				_showcase_focus_is_toy = true
				_showcase_focus_quality = str(selected_toy.get("quality", ""))
				return selected_toy.get("position", Vector3(5.0, 1.35, 6.65))
	return Vector3(5.0, 1.35, 6.65)


func _start_showcase_inspection() -> void:
	_showcase_inspecting = true
	_showcase_inspection_time = randf_range(SHOWCASE_INSPECTION_MIN, SHOWCASE_INSPECTION_MAX)
	_personality_scan_index = maxi(0, visit_number - 1) if personality_name == "Коллекционер" else 0
	_showcase_look_target = _find_showcase_look_target()
	wander_pause = _showcase_inspection_time
	var showcase_action := "admire_display"
	match personality_name:
		"Коллекционер":
			showcase_action = "browse_collection"
		"Практик":
			showcase_action = "inspect_quality"
		"Перфекционист":
			showcase_action = "inspect_details"
		"Весельчак":
			showcase_action = "playful_hop"
		"Модница":
			showcase_action = "pose_showcase"
	_start_personality_action(showcase_action, _showcase_inspection_time, false)
	match _showcase_focus_quality:
		"Идеальное":
			set_emotion("amazed", 2.2)
		"Отличное":
			set_emotion("surprised", 2.0)
		_:
			set_emotion("curious", _showcase_inspection_time)


func _choose_wander_target() -> void:
	if walking_to_showcase:
		walking_to_showcase = false
		_start_showcase_inspection()
		return
	if _has_showcase_toys() and showcase_visit_cooldown <= 0.0 and randf() < 0.48:
		wander_target = Vector3(randf_range(4.65, 5.35), 0.0, 7.82)
		walking_to_showcase = true
		wander_pause = 0.0
		return
	wander_target = Vector3(randf_range(-7.5, 7.5), 0.0, randf_range(8.6, 37.0))
	wander_pause = randf_range(1.2, 3.0)


func _process_delivery_reaction(delta: float) -> void:
	_delivery_reaction_elapsed += delta
	var progress := clampf(_delivery_reaction_elapsed / _delivery_reaction_duration, 0.0, 1.0)
	var envelope := sin(progress * PI)
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		var jump_strength := 0.15 if _emotion == "amazed" else 0.095
		if personality_name == "Весельчак":
			jump_strength *= 1.30
		elif personality_name == "Практик":
			jump_strength *= 0.72
		body.position.y = _body_home_position.y + absf(sin(_delivery_reaction_elapsed * 11.5)) * jump_strength * envelope
	var head := get_node_or_null("CatHead") as Node3D
	if head != null:
		head.rotation.x = sin(_delivery_reaction_elapsed * 7.8) * (0.10 if personality_name == "Практик" else 0.14) * envelope
		head.rotation.y = sin(_delivery_reaction_elapsed * 9.2) * (0.23 if personality_name == "Модница" else 0.17) * envelope
		if personality_name == "Перфекционист":
			head.rotation.x += 0.035 * envelope
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		tail.rotation.z = _tail_home_rotation.z + sin(_delivery_reaction_elapsed * 18.0) * 0.30 * envelope
		tail.rotation.x = _tail_home_rotation.x + cos(_delivery_reaction_elapsed * 13.0) * 0.09 * envelope
	for leg_name in ["CatFrontLegLeft", "CatFrontLegRight"]:
		var leg := get_node_or_null(leg_name) as Node3D
		if leg != null:
			var offset := 0.0 if leg_name.ends_with("Left") else PI
			leg.position.y = 0.205 + maxf(0.0, sin(_delivery_reaction_elapsed * 12.5 + offset)) * 0.09 * envelope
			leg.rotation.x = -0.25 * envelope
	_apply_emotion_face(1.0)
	if _delivery_reaction_elapsed >= _delivery_reaction_duration:
		queue_free()


func _process_timeout_reaction(delta: float) -> void:
	_timeout_reaction_elapsed += delta
	var progress := clampf(_timeout_reaction_elapsed / TIMEOUT_REACTION_DURATION, 0.0, 1.0)
	var envelope := sin(progress * PI)
	var body := get_node_or_null("CatBody") as Node3D
	if body != null:
		body.position = _body_home_position + Vector3(0.0, -0.045 * envelope, 0.0)
		body.rotation = _body_home_rotation + Vector3(0.075 * envelope, 0.0, 0.0)
	var head := get_node_or_null("CatHead") as Node3D
	if head != null:
		head.rotation.x = 0.22 * envelope
		head.rotation.y = -0.10 * envelope
	var tail := get_node_or_null("CatTail") as Node3D
	if tail != null:
		tail.rotation = _tail_home_rotation + Vector3(0.0, 0.0, -0.22 * envelope)
	for leg_name in ["CatFrontLegLeft", "CatFrontLegRight"]:
		var leg := get_node_or_null(leg_name) as Node3D
		if leg != null:
			leg.position.y = 0.205 - 0.025 * envelope
	_apply_emotion_face(1.0)
	if _timeout_reaction_elapsed >= TIMEOUT_REACTION_DURATION:
		queue_free()


func _apply_emotion_face(blink_scale: float) -> void:
	var eye_width := 1.0
	var eye_height := 1.0
	match _emotion:
		"happy":
			eye_height = 0.78
		"excited":
			eye_width = 1.10
			eye_height = 1.20
		"amazed", "surprised":
			eye_width = 1.16
			eye_height = 1.48
		"impatient":
			eye_height = 0.86
		"disappointed":
			eye_height = 0.68
	for eye_name in _eye_home_scales:
		var eye := get_node_or_null(str(eye_name)) as Node3D
		if eye != null:
			var home_scale: Vector3 = _eye_home_scales[eye_name]
			var glint_scale := 0.68 if str(eye_name).begins_with("CatEyeGlint") else 1.0
			eye.scale = Vector3(home_scale.x * eye_width * glint_scale, home_scale.y * eye_height * blink_scale * glint_scale, home_scale.z)
	for brow_name in _brow_home_rotations:
		var brow := get_node_or_null(str(brow_name)) as Node3D
		if brow != null:
			var side := -1.0 if str(brow_name).ends_with("Left") else 1.0
			var home_rotation: Vector3 = _brow_home_rotations[brow_name]
			var home_position: Vector3 = _brow_home_positions[brow_name]
			var brow_tilt := -side * deg_to_rad(7.0)
			var brow_raise := 0.0
			match _emotion:
				"excited", "amazed", "surprised", "curious":
					brow_raise = 0.025
					brow_tilt = side * deg_to_rad(5.0)
				"impatient":
					brow_tilt = -side * deg_to_rad(18.0)
				"disappointed":
					brow_raise = -0.012
					brow_tilt = side * deg_to_rad(14.0)
			brow.rotation = home_rotation + Vector3(0.0, 0.0, brow_tilt)
			brow.position = home_position + Vector3(0.0, brow_raise, 0.0)
	for mouth_name in _mouth_home_rotations:
		var mouth := get_node_or_null(str(mouth_name)) as Node3D
		if mouth != null:
			var side := -1.0 if str(mouth_name) == "CatMouth" else 1.0
			var home_rotation: Vector3 = _mouth_home_rotations[mouth_name]
			var home_position: Vector3 = _mouth_home_positions[mouth_name]
			var angle := deg_to_rad(32.0)
			var mouth_y := 0.008
			match _emotion:
				"happy", "excited", "amazed":
					angle = deg_to_rad(38.0)
					mouth_y = 0.018
				"disappointed":
					angle = deg_to_rad(12.0)
					mouth_y = -0.018
				"impatient":
					angle = deg_to_rad(8.0)
					mouth_y = -0.008
				"surprised":
					angle = deg_to_rad(4.0)
					mouth_y = -0.006
			mouth.rotation = home_rotation + Vector3(0.0, 0.0, side * angle)
			mouth.position = home_position + Vector3(0.0, mouth_y, 0.0)
	var open_mouth := get_node_or_null("CatOpenMouth") as Node3D
	if open_mouth != null:
		open_mouth.visible = _emotion == "surprised" or _emotion == "amazed"
	for cheek_name in ["CatCheekLeft", "CatCheekRight"]:
		var cheek := get_node_or_null(cheek_name) as Node3D
		if cheek != null:
			cheek.visible = _emotion == "happy" or _emotion == "excited" or _emotion == "amazed"


func _animate_face_and_tail(delta: float, is_walking_now: bool) -> void:
	var head := get_node_or_null("CatHead") as Node3D
	var tail := get_node_or_null("CatTail") as Node3D
	var desired_yaw := sin(idle_time * 0.62) * 0.12
	var desired_pitch := sin(idle_time * 1.4) * 0.035
	var personality_head_roll := 0.0
	var gaze_x := 0.0
	var gaze_y := 0.0
	match _personality_action:
		"daydream", "admire_display":
			desired_yaw += 0.30 + sin(idle_time * 0.75) * 0.08
			desired_pitch -= 0.16
		"scan_surroundings", "browse_collection":
			desired_yaw += sin(_personality_action_elapsed * 2.8) * (0.24 if _personality_action == "scan_surroundings" else 0.10)
			desired_pitch -= 0.015
		"check_order", "inspect_quality":
			desired_pitch += 0.12 + sin(_personality_action_elapsed * 3.0) * 0.025
			desired_yaw += sin(_personality_action_elapsed * 2.0) * 0.045
		"inspect_paws":
			desired_pitch += 0.20
			desired_yaw -= 0.08
		"inspect_details":
			desired_pitch += 0.17 + sin(_personality_action_elapsed * 4.0) * 0.025
			desired_yaw += sin(_personality_action_elapsed * 3.2) * 0.13
			gaze_x = sin(_personality_action_elapsed * 4.2) * 0.018
		"playful_hop":
			desired_yaw += sin(_personality_action_elapsed * 5.2) * 0.18
		"pose", "pose_showcase":
			desired_yaw += 0.18
			personality_head_roll = -0.13
			desired_pitch -= 0.035
	if _showcase_inspecting:
		var local_target := to_local(_showcase_look_target)
		var horizontal_distance := maxf(0.15, Vector2(local_target.x, local_target.z).length())
		desired_yaw = clampf(atan2(-local_target.x, -local_target.z), -0.82, 0.82)
		desired_pitch = clampf(atan2(local_target.y - 0.91, horizontal_distance), -0.18, 0.22)
		gaze_x = clampf(local_target.x / horizontal_distance, -1.0, 1.0) * 0.018
		gaze_y = clampf((local_target.y - 0.91) / horizontal_distance, -1.0, 1.0) * 0.012
	elif not is_walking_now:
		desired_pitch += sin(idle_time * 1.75) * 0.025
	if _showcase_inspecting:
		match _personality_action:
			"admire_display":
				desired_yaw += sin(_personality_action_elapsed * 0.9) * 0.055
				desired_pitch -= 0.025
			"browse_collection":
				desired_yaw += sin(_personality_action_elapsed * 2.8) * 0.11
			"inspect_quality":
				desired_pitch += 0.045
			"inspect_details":
				desired_yaw += sin(_personality_action_elapsed * 3.2) * 0.12
				desired_pitch += 0.035
				gaze_x += sin(_personality_action_elapsed * 4.2) * 0.018
			"playful_hop":
				desired_yaw += sin(_personality_action_elapsed * 5.2) * 0.09
			"pose_showcase":
				desired_yaw += 0.045
	if head != null:
		head.rotation.y = lerp_angle(head.rotation.y, desired_yaw, minf(1.0, delta * (5.0 if _showcase_inspecting else 2.8)))
		head.rotation.x = lerpf(head.rotation.x, desired_pitch, minf(1.0, delta * 3.5))
		head.rotation.z = sin(idle_time * 1.15) * 0.018 + personality_head_roll

	for eye_name in _eye_home_positions:
		var eye := get_node_or_null(str(eye_name)) as Node3D
		if eye != null:
			var home: Vector3 = _eye_home_positions[eye_name]
			eye.position = home + Vector3(gaze_x, gaze_y, 0.0)

	var blink_scale := 0.16 if fposmod(idle_time, 4.7) < 0.14 else 1.0
	_apply_emotion_face(blink_scale)

	for ear_name in _ear_home_rotations:
		var ear := get_node_or_null(str(ear_name)) as Node3D
		if ear != null:
			var home_rotation: Vector3 = _ear_home_rotations[ear_name]
			var side := -1.0 if str(ear_name).ends_with("Left") else 1.0
			var perk := 0.08 if _showcase_inspecting else 0.0
			var emotion_perk := 0.0
			if _emotion in ["excited", "amazed", "surprised"]:
				emotion_perk = 0.10
			elif _emotion in ["impatient", "disappointed"]:
				emotion_perk = -0.06
			var twitch := sin(idle_time * 5.1 + (0.0 if side < 0.0 else PI)) * 0.035
			ear.rotation = home_rotation + Vector3(-(perk + emotion_perk) * 0.5, 0.0, twitch - side * (perk + emotion_perk))

	if tail != null:
		var tail_rate := 2.8 + (1.6 if _showcase_inspecting else 0.0) + (1.0 if is_walking_now else 0.0)
		var tail_sway := 0.10 + (0.07 if _showcase_inspecting else 0.0) + (0.04 if is_walking_now else 0.0)
		if personality_name == "Практик":
			tail_sway *= 0.58
		elif personality_name == "Весельчак":
			tail_rate *= 1.35
			tail_sway += 0.055
		elif personality_name == "Модница":
			tail_sway += 0.025
		elif personality_name == "Перфекционист" and _personality_action == "inspect_details":
			tail_sway *= 0.55
		tail.rotation = _tail_home_rotation
		tail.rotation.z += sin(idle_time * tail_rate) * tail_sway
		if _personality_action in ["pose", "pose_showcase"]:
			tail.rotation.x -= 0.10
			tail.rotation.z += 0.10
		tail.rotation.x += cos(idle_time * 1.7) * 0.035
		if _emotion == "impatient":
			tail.rotation.z += sin(idle_time * 10.0) * 0.10
		elif _emotion == "disappointed":
			tail.rotation.z -= 0.09
		var tail_tip := tail.get_node_or_null("CatTailTip") as Node3D
		if tail_tip != null:
			tail_tip.rotation.y = sin(idle_time * (4.2 if _showcase_inspecting else 3.4)) * (0.24 if _showcase_inspecting else 0.18)


func _animate_body_and_legs(delta: float, gait_weight: float) -> void:
	var body := get_node_or_null("CatBody") as Node3D
	var gait := clampf(gait_weight, 0.0, 1.0)
	_gait_phase += delta * (7.8 + _current_speed * 2.7) * gait
	var breathing := sin(idle_time * 2.2) * 0.018 * (1.0 - gait)
	var bounce := absf(sin(_gait_phase * 2.0)) * 0.055 * gait
	var personality_bounce := 0.0
	var personality_roll := 0.0
	var personality_lean := 0.0
	if _personality_action == "playful_hop":
		personality_bounce = absf(sin(_personality_action_elapsed * 8.5)) * 0.085
	elif _personality_action in ["pose", "pose_showcase"]:
		personality_roll = sin(_personality_action_elapsed * 2.0) * 0.065
	elif _personality_action in ["inspect_details", "inspect_quality"]:
		personality_lean = -0.035
	elif _personality_action == "daydream":
		personality_roll = 0.035
	var mood_bounce := 0.0
	var mood_drop := 0.0
	if _emotion in ["happy", "excited", "amazed"]:
		mood_bounce = absf(sin(idle_time * 6.2)) * 0.018
	elif _emotion == "disappointed":
		mood_drop = -0.035
	if body != null:
		body.position = _body_home_position + Vector3(0.0, breathing + bounce + mood_bounce + mood_drop + personality_bounce, personality_lean)
		body.rotation = _body_home_rotation + Vector3(0.035 * gait + (0.055 if _emotion == "disappointed" else 0.0), 0.0, sin(_gait_phase) * 0.045 * gait + personality_roll)

	var leg_names := ["CatFrontLegLeft", "CatFrontLegRight", "CatBackLegLeft", "CatBackLegRight"]
	var paw_names := ["CatFrontPawLeft", "CatFrontPawRight", "CatBackPawLeft", "CatBackPawRight"]
	for leg_index in range(leg_names.size()):
		var front := leg_index < 2
		var left_or_back := leg_index == 0 or leg_index == 3
		var phase_offset := 0.0 if left_or_back else PI
		var phase := _gait_phase + phase_offset
		var swing := sin(phase) * gait
		var lift := maxf(0.0, sin(phase)) * 0.060 * gait
		if _emotion == "impatient" and leg_index == 0:
			lift += absf(sin(idle_time * 9.0)) * 0.035
		elif _emotion in ["excited", "amazed"] and front:
			lift += maxf(0.0, sin(idle_time * 7.0 + phase_offset)) * 0.025
		if _personality_action == "inspect_paws" and leg_index == 0:
			lift += 0.07
		var leg := get_node_or_null(leg_names[leg_index]) as Node3D
		var paw := get_node_or_null(paw_names[leg_index]) as Node3D
		var base_leg_y := 0.205
		var base_leg_z := -0.18 if front else 0.265
		var base_paw_y := 0.12
		var base_paw_z := -0.16 if front else 0.27
		if leg != null:
			leg.position = Vector3(-0.235 if leg_index == 0 or leg_index == 2 else 0.235, base_leg_y + lift, base_leg_z + swing * 0.075)
			leg.rotation.x = cos(phase) * 0.19 * gait
		if paw != null:
			paw.position = Vector3(-0.23 if leg_index == 0 or leg_index == 2 else 0.23, base_paw_y + lift, base_paw_z + swing * 0.075)
			paw.rotation.x = -0.24 if _personality_action == "inspect_paws" and leg_index == 0 else cos(phase) * 0.12 * gait


func _process(delta: float) -> void:
	idle_time += delta
	if _dialogue_time_left > 0.0 and not _delivery_reaction_active and not _timeout_reaction_active:
		_dialogue_time_left = maxf(0.0, _dialogue_time_left - delta)
		if _dialogue_time_left <= 0.0 and _dialogue_label != null:
			_dialogue_label.visible = false
			_refresh_emotion_mark()
	if _timeout_reaction_active:
		_process_timeout_reaction(delta)
		return
	if _delivery_reaction_active:
		_process_delivery_reaction(delta)
		return

	if _emotion_time_left > 0.0:
		_emotion_time_left = maxf(0.0, _emotion_time_left - delta)
		if _emotion_time_left <= 0.0 and _emotion != "neutral":
			if _showcase_inspecting:
				set_emotion("curious", _showcase_inspection_time)
			else:
				set_emotion("neutral")
	showcase_visit_cooldown = maxf(0.0, showcase_visit_cooldown - delta)
	if _showcase_inspecting:
		_showcase_inspection_time = maxf(0.0, _showcase_inspection_time - delta)
		if _showcase_inspection_time <= 0.0:
			_showcase_inspecting = false
			_showcase_focus_is_toy = false
			_showcase_look_target = Vector3.ZERO
			_showcase_focus_quality = ""
			_clear_personality_action()
			_personality_action_cooldown = randf_range(8.0, 12.0)
			if _emotion in ["curious", "surprised", "amazed"]:
				set_emotion("neutral")
			showcase_visit_cooldown = randf_range(22.0, 36.0)

	_tick_personality_behavior(delta)

	var flat_target := Vector3(wander_target.x, global_position.y, wander_target.z)
	var offset := flat_target - global_position
	if wander_pause > 0.0:
		_current_speed = move_toward(_current_speed, 0.0, delta * 3.6)
		wander_pause = maxf(0.0, wander_pause - delta)
	elif offset.length() < 0.22:
		_current_speed = move_toward(_current_speed, 0.0, delta * 4.0)
		_choose_wander_target()
	else:
		var direction := offset.normalized()
		_current_speed = move_toward(_current_speed, walk_speed, delta * 2.4)
		global_position += direction * _current_speed * delta
		rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.0))

	var gait_weight := get_gait_weight()
	_animate_body_and_legs(delta, gait_weight)
	_animate_face_and_tail(delta, gait_weight > 0.12)
	_update_cat_audio(delta)



func _update_cat_audio(delta: float) -> void:
	_cat_step_timer -= delta
	_cat_idle_sound_timer -= delta
	if is_walking() and _cat_step_timer <= 0.0:
		AudioManager.play_3d("cat_step", global_position, "Cats", -13.0)
		_cat_step_timer = 0.46
	elif not is_walking() and _cat_idle_sound_timer <= 0.0:
		if _emotion in ["happy", "excited", "amazed", "content"]:
			AudioManager.play_3d("cat_purr", global_position, "Cats", -13.0)
			_cat_idle_sound_timer = randf_range(12.0, 19.0)
		else:
			AudioManager.play_3d("cat_meow", global_position, "Cats", -13.0)
			_cat_idle_sound_timer = randf_range(15.0, 24.0)
