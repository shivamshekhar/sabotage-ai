class_name ProfanityFilter
extends RefCounted
## Says whether a name contains a swear word or a slur, so nobody can call their hero by one. It works offline and calls nothing: the words are the open-source better_profanity package's list
## (assets/data/profanity/wordlist.json, fetched by tools/dev/fetch_profanity_words.py: English from better_profanity, MIT, and Hindi in Latin letters, "Hinglish", from the LDNOOBW lists, CC BY 4.0; see LICENSE-ASSETS.md). That package is Python, which a game on a phone or in a browser cannot run, so
## this is only the small amount of matching a name needs on top of its list, following the package's own idea of "leetspeak": digits that stand for letters (f4ck, sh1t, a55) are read as the letters.
##
## A name is a few letters, so it is checked as a whole and a bit harder than a sentence: the package matches whole words only, which lets "xxfuckxx" through. Here the name also fails if it contains
## a listed word of MIN_PART letters or more (spaces, underscores and hyphens ignored: "f_u_c_k"), except inside a harmless word of ALLOWED_WORDS ("hello", "grape", ...: the package's whitelist idea).
## No filter is perfect: a few innocent words are refused, and a clever spelling can get by.
##
##   if ProfanityFilter.contains("sh1t"):
##       show_refusal()

# LEET: the digits that are read as the letter they look like (the package's own table, turned round). "1" is an i or an l: both are tried.
const LEET := {"0": "o", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b"}
const ONE_AS: Array[String] = ["i", "l"]

# MIN_PART: the shortest listed word that is looked for inside a longer name (shorter ones, "ass", "tit", only count when they are the whole name or a whole part of it: "Classy" is fine).
const MIN_PART := 4

# ALLOWED_WORDS: harmless words that contain a listed word, taken out of a name before it is searched for parts (so "Hello", "Grape" and "Basement" are fine).
const ALLOWED_WORDS: Array[String] = [
	"hello", "shell", "shelly", "shellac", "grape", "grapes", "therapist", "analyst", "analysis", "banal", "canal", "basement", "cocktail", "dickens", "penistone", "scunthorpe", "assassin",
	"classic", "classy", "class", "glass", "grass", "brass", "bass", "bassist", "mass", "massive", "pass", "passage", "passion", "compass", "assess", "assist", "assume", "assure", "cassette",
	"chutney", "pakistan", "pakistani",
]

static var _words: Dictionary = {}          # every listed word, in the form names are compared in (letters only) -> true
static var _long_words: Array[String] = []  # the listed words of MIN_PART letters or more
static var _loaded := false


## True if `text` (a name) contains a listed word: as a whole, as one of its parts (split at anything that is not a letter or a digit), or inside it (see above).
static func contains(text: String) -> bool:
	_ensure_loaded()
	for variant in ONE_AS:
		var squashed := _letters(text, variant)
		if squashed == "":
			continue
		if _words.has(squashed):
			return true
		for part in _parts(text):
			if _words.has(_letters(part, variant)):
				return true
		var rest := squashed
		for allowed in ALLOWED_WORDS:
			rest = rest.replace(allowed, "")
		for word in _long_words:
			if rest.contains(word):
				return true
	return false


## `text` as letters only: lower case, digits read as the letters they look like (`one_as` for "1"), everything else (spaces, punctuation) dropped.
static func _letters(text: String, one_as: String) -> String:
	var out := ""
	for character in text.to_lower():
		if character == "1":
			out += one_as
		elif LEET.has(character):
			out += LEET[character]
		elif character >= "a" and character <= "z":
			out += character
	return out


## The parts of a name between spaces, underscores, hyphens and the like.
static func _parts(text: String) -> PackedStringArray:
	var parts := PackedStringArray()
	var current := ""
	for character in text.to_lower():
		if (character >= "a" and character <= "z") or (character >= "0" and character <= "9"):
			current += character
		elif current != "":
			parts.append(current)
			current = ""
	if current != "":
		parts.append(current)
	return parts


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AssetPaths.PROFANITY_WORDLIST))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ProfanityFilter: cannot read %s" % AssetPaths.PROFANITY_WORDLIST)
		return
	for word: String in (parsed as Dictionary).get("words", []):
		for variant in ONE_AS:
			var form := _letters(word, variant)
			if form == "" or _words.has(form):
				continue
			_words[form] = true
			if form.length() >= MIN_PART:
				_long_words.append(form)
