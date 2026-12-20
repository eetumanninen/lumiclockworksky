extends RefCounted
## All dialogue. Each line: [speaker, expression, text]. Speaker "narr" = narration card.
## Lines starting with "!" are commands: ["!music", name], ["!wait", seconds], ["!sfx", name], ["!flash"].
##
## This file is pure data (no logic), kept separate so the writing can be
## edited without touching game code. Who reads what:
##   D               -> dialogue.gd, played by level.gd / ending.gd
##   BARKS           -> boss.gd / boss_core.gd, shown in the HUD mid-fight
##   FRAGMENTS       -> hud.gd, when a memory fragment is picked up
##   TRIGGERS        -> level.gd, keyed by the digits 1-9 placed in the maps
##   CHAPTER_START   -> level.gd, the conversation that opens each chapter
## Expressions in each line pick a portrait: assets/portraits/<speaker>_<expression>.png

## Display names and name-plate colours per speaker id.
const NAMES := {
	"lumi": "Lumi", "pip": "Pip", "papa": "Papa", "core": "Heart of Halcyon", "kettle": "Steamwarden Kettle",
	"vesper": "Vesper", "noor": "Archivist Noor", "narr": "",
}
const COLORS := {
	"lumi": Color("ff8fb8"), "pip": Color("6ff5ff"), "papa": Color("ffcf5c"), "core": Color("ff4d5e"),
	"kettle": Color("ffb347"), "vesper": Color("c9a8ff"), "noor": Color("f2c14e"), "narr": Color("ffffff"),
}
## which side the portrait stands on
const SIDE := {"lumi": 0, "pip": 1, "papa": 1, "core": 1, "kettle": 1, "vesper": 1, "noor": 1}

## Every conversation in the game, keyed by scene id.
const D := {
	"intro": [
		["!music", "title"],
		["narr", "", "Halcyon. A city that floats above the clouds, beneath a sky made of glass."],
		["narr", "", "Ten years ago, the dome fell quiet. The people went to sleep, waiting for better days."],
		["narr", "", "One of them is about to wake up."],
	],
	"prologue_start": [
		["pip", "neutral", "...Lumi? Luuumi. Wakey wakey! Systems check: are your eyes open?"],
		["lumi", "surprised", "Wha— a talking... teacup?"],
		["pip", "worried", "Teacup?! I'm a Personal Integrated Pal. Pip, for short. Your dad built me!"],
		["lumi", "neutral", "Papa did? ...Where is he? Why is everything so quiet?"],
		["pip", "neutral", "He's way up top, at the Heart Engine. He asked me to wake you when it was time."],
		["pip", "happy", "And it's time! So let's go see him, okay?"],
		["lumi", "determined", "Okay. Up top. ...Huh. My arm feels heavy."],
		["pip", "happy", "That's your new arm! He made it extra strong. Please don't punch any walls."],
	],
	"prologue_grapple": [
		["pip", "neutral", "See that big gap? Aim at the bridge overhead and click. Your arm has a grappling hook!"],
		["lumi", "happy", "Papa always did love his gadgets."],
	],
	"prologue_enemy": [
		["pip", "worried", "Careful! That's a city guard turret. They've all gone super grumpy lately."],
		["lumi", "neutral", "Can I... hook it?"],
		["pip", "happy", "Hook it, zip to it, bonk it! Very aggressive. Very efficient."],
	],
	"prologue_bullets": [
		["pip", "worried", "Drones ahead. They shoot pretty lights. Don't touch the pretty lights."],
		["lumi", "neutral", "Noted."],
		["pip", "neutral", "Brushing right past them charges your Overdrive, though! Fill it up and press Q to clear the air."],
	],
	"prologue_end": [
		["lumi", "sad", "Pip... where is everyone? Every house we passed was empty."],
		["pip", "worried", "They're... sleeping. In the Cradle. Your dad will explain everything."],
		["lumi", "determined", "Then let's not keep him waiting."],
	],
	"steam_start": [
		["pip", "happy", "The Steamworks! This is where Halcyon makes all its... steam."],
		["lumi", "neutral", "You don't actually know what it makes, do you."],
		["pip", "happy", "I know it's LOUD!"],
		["lumi", "neutral", "Pip. You said the Wardens keep the city safe. Will they let me through?"],
		["pip", "worried", "...Probably not. They've been told nobody goes up."],
	],
	"steam_shaft": [
		["pip", "neutral", "Up the shaft! Platforms let you hop up through them. Or hook the walls and reel in with W."],
	],
	"kettle_pre": [
		["!music", ""],
		["kettle", "neutral", "HALT. LITTLE ONE. RETURN TO THE LOWER TOWN."],
		["lumi", "surprised", "A giant teapot?!"],
		["kettle", "angry", "I AM STEAMWARDEN KETTLE. I KEEP THE PRESSURE STEADY. I KEEP THE LITTLE ONES SAFE."],
		["lumi", "determined", "I'm going to see my Papa. Please move."],
		["kettle", "angry", "NEGATIVE. ENGINEER'S ORDERS: NO ONE GOES UP. ...ESPECIALLY NOT YOU."],
		["lumi", "surprised", "...Especially me?"],
	],
	"kettle_post": [
		["kettle", "sad", "PRESSURE... DROPPING... Little one. You are strong now. He would... be glad."],
		["lumi", "sad", "Kettle? You know my Papa?"],
		["kettle", "sad", "WE ARE... HIS. All of us. His worry... with a lid on it..."],
		["pip", "sad", "..."],
		["lumi", "neutral", "Pip. What did he mean, 'his'?"],
		["pip", "worried", "I... Let's keep moving. Please?"],
	],
	"garden_start": [
		["lumi", "happy", "Flowers! Everything's blooming!"],
		["pip", "happy", "Your dad planted half of these himself. He said you'd want something pretty to look at when you woke up."],
		["lumi", "neutral", "...Pip. How long was I asleep?"],
		["pip", "worried", "...A while."],
	],
	"garden_mid": [
		["pip", "neutral", "No ground up here! Swing ring to ring. Let go at the top of the arc to fly farther."],
	],
	"vesper_pre": [
		["!music", ""],
		["vesper", "smile", "Oh my. A visitor in my garden. It has been so very long."],
		["lumi", "neutral", "Are you a Warden too?"],
		["vesper", "smile", "Vesper, keeper of the blooms. Ten years I've tended them. Ten years, and no one to see them."],
		["lumi", "surprised", "Ten years?! But everyone's asleep in the Cradle—"],
		["vesper", "sad", "Asleep? Sweet thing. The Cradle has been empty since the day the last ship left."],
		["lumi", "sad", "That's... that's not true. Pip?"],
		["vesper", "angry", "Turn back. Some flowers wilt when they learn the truth. I won't let you wilt."],
	],
	"vesper_post": [
		["vesper", "sad", "Ahh... you didn't wilt at all. You bloomed."],
		["vesper", "smile", "Take a flower up to him, would you? He always liked the yellow ones."],
		["lumi", "sad", "Pip. You knew. The city's empty, isn't it?"],
		["pip", "sad", "...I'm sorry. He made me promise not to tell you until you were ready."],
		["lumi", "cry", "Is Papa... is he even...?"],
		["pip", "sad", "He's up there. I promise you he's up there. Just... not the way you remember."],
	],
	"archive_start": [
		["lumi", "determined", "No more secrets, Pip. Whatever's up there, I want to know."],
		["pip", "sad", "Then this is the right place. The Archive remembers everything."],
	],
	"archive_mid": [
		["pip", "worried", "It's a long way up. If you fall, you only fall to the last floor. ...Probably."],
	],
	"noor_pre": [
		["!music", ""],
		["noor", "neutral", "Please keep your voice down. This is a library."],
		["lumi", "determined", "I want to see the records. All of them."],
		["noor", "neutral", "Records of the Stillness are restricted. By order of the chief engineer."],
		["lumi", "determined", "He's my father."],
		["noor", "sad", "I know. That is precisely why. Some books are written so that someone never has to read them."],
		["noor", "surprised", "...You've decided anyway. Then I'm afraid the library is closing."],
	],
	"noor_post": [
		["noor", "sad", "Very well. The record, then."],
		["!music", "sad"],
		["narr", "", "RECORD 0001 — The dome began to fail. Halcyon was evacuated in a single day."],
		["narr", "", "RECORD 0002 — One patient was too injured to be moved. Her father refused to leave her."],
		["narr", "", "RECORD 0003 — To keep the sky from falling, Engineer Bram joined his mind to the Heart Engine."],
		["noor", "sad", "He has been holding up the sky for ten years, Lumi. For you."],
		["noor", "neutral", "And now the ship has returned. To let it in, the Heart must open the dome. It will take everything he has left."],
		["lumi", "cry", "...Then I'll tell him not to. We'll find another way."],
		["noor", "sad", "You can try. But I think you already know what kind of man he is."],
	],
	"heart_start": [
		["!music", "sad"],
		["pip", "sad", "Lumi... before we go in. There's something I should tell you."],
		["lumi", "neutral", "You're part of him. Aren't you."],
		["pip", "worried", "...How did you know?"],
		["lumi", "sad", "You make the same terrible jokes."],
		["pip", "sad", "He split himself up to run the city. The Wardens got his fear. I got... the part that knew you'd have to leave."],
		["lumi", "determined", "Then help me get through to the rest of him."],
		["pip", "happy", "Always."],
		["!music", "final"],
	],
	"heart_mid": [
		["pip", "worried", "The Heart is right ahead. Whatever happens in there... I'm proud of you. So is he."],
	],
	"core_pre": [
		["!music", ""],
		["core", "angry", "LUMI. TURN BACK. THE UPPER AIR WILL HURT YOU."],
		["lumi", "sad", "Papa! It's me! The ship is here, we can both—"],
		["core", "angry", "THERE IS NO 'BOTH'. IF THE DOME OPENS, THE HEART STOPS. IF THE HEART STOPS—"],
		["core", "angry", "I CAN STILL PROTECT YOU. STAY DOWN THERE, WHERE IT'S SAFE. FOREVER, IF YOU HAVE TO."],
		["lumi", "cry", "That's not you talking. That's just your fear."],
		["lumi", "determined", "I'm going to beat it. And then I'm going to give you a hug."],
	],
	"core_post": [
		["!music", "sad"],
		["papa", "smile", "...There she is. My brave girl."],
		["lumi", "cry", "Papa... I don't want to go without you."],
		["papa", "sad", "I know. But there's a whole world waiting for you down there. Real sky. Real flowers. People."],
		["papa", "smile", "And I'll be in the wind every time you swing that ridiculous arm."],
		["pip", "sad", "Lumi... I'm going with him. We're the same, after all."],
		["lumi", "cry", "Pip, no—"],
		["pip", "happy", "Hey. I did my job. I woke you up."],
		["papa", "cry", "Good morning, Lumi."],
		["papa", "smile", "...Goodbye, sweetheart."],
	],
	"ending": [
		["!music", "title"],
		["narr", "", "That day, the dome of Halcyon opened for the first time in ten years."],
		["narr", "", "Sunlight poured in. Warm, and real."],
		["narr", "", "The ship carried one passenger home."],
	],
	"epilogue": [
		["narr", "", "One year later."],
		["lumi", "happy", "Morning, Papa. Morning, Pip."],
		["lumi", "neutral", "I planted the yellow ones. They're doing great. The wind's strong today."],
		["lumi", "happy", "...I'll swing by again tomorrow."],
	],
	"epilogue_secret": [
		["narr", "", "On her arm, a little pink light blinked twice. Like someone saying hello."],
	],
}

## Mid-fight barks: [speaker, expression, text]
const BARKS := {
	"kettle": [["kettle", "angry", "THE AIR UP THERE IS THIN, LITTLE ONE!"], ["kettle", "angry", "GO HOME! GO HOME! GO HOME!"],
			["kettle", "angry", "PRESSURE CRITICAL! WHISTLE PROTOCOL!"]],
	"vesper": [["vesper", "smile", "Dance with me a little longer."], ["vesper", "angry", "You can't climb out of grief, little bud."],
			["vesper", "sad", "Every petal here was planted for you."]],
	"noor": [["noor", "neutral", "Overdue. Overdue. Overdue."], ["noor", "surprised", "Please return to the lower floors."],
			["noor", "sad", "Every page in this library is about you, you know."], ["noor", "sad", "The last page. ...I'm sorry."]],
	"core": [["core", "angry", "I LOST EVERYONE. I WON'T LOSE YOU TOO."], ["core", "angry", "IF YOU LEAVE... WHO WILL REMEMBER ME?"],
			["core", "angry", "I'M SCARED, LUMI. I'M SO SCARED."]],
	"papa_lullaby": [["papa", "smile", "...Lumi? Look at you. You got so tall."], ["papa", "smile", "Your arm's working. I knew pink was the right call."],
			["papa", "sad", "I'm sorry I was scared. I'm not anymore."], ["papa", "smile", "It's okay, sweetheart. You can let go now."],
			["papa", "cry", "Open the sky."]],
}

## Memory fragments (Papa's logs)
const FRAGMENTS := [
	"LOG 001 — The last ship left this morning. The doctors said moving her would kill her. So we stay. Just the two of us. We've always been a good team.",
	"LOG 019 — Finished her new arm today. Gave it a grappling hook and a pink light. She'll pretend she hates the pink.",
	"LOG 027 — Gave her my old red scarf. She said it smells like engine grease. She hasn't taken it off since.",
	"LOG 044 — The dome leaks air faster than I can patch it. The Heart Engine needs a mind to steer it. A whole one, all the time.",
	"LOG 046 — Built a little helper to wake her when I can't. Gave it my sense of humor. Sorry, sweetheart.",
	"LOG 112 — The Wardens carry pieces of me now. My fear went into them. I couldn't cut it out without cutting out the rest.",
	"LOG 3650 — A signal from the surface. The ship is coming back for her. To open the dome, the Heart must give everything it has left. ...That's alright. That's what it's for.",
	"LOG ???? — Lumi. If you're reading this, you climbed all the way up. Of course you did. I'm so proud of you.",
]
## fragment ids per chapter, in map reading order (top-to-bottom, left-to-right)
const CHAPTER_FRAGMENTS := {"prologue": [0], "steam": [1, 2], "garden": [3, 4], "archive": [5, 6], "heart": [7]}

## Level triggers: digit -> {type, id/text}
const TRIGGERS := {
	"prologue": {
		"1": {"hint": "A / D to move  •  SPACE to jump (hold for higher)  •  ESC: pause & see all controls"},
		"2": {"dialog": "prologue_grapple", "hint": "Aim with the mouse  •  CLICK & HOLD to grapple and swing  •  release to fly"},
		"3": {"hint": "Swing ring to ring!  W / S reel the chain in and out  •  SPACE while hooked = grapple-jump"},
		"4": {"dialog": "prologue_enemy", "hint": "Grapple an enemy to ZIP-STRIKE it"},
		"5": {"dialog": "prologue_bullets", "hint": "SHIFT or RIGHT-CLICK to dash (invulnerable)  •  graze bullets to charge Overdrive  •  Q to Burst"},
		"6": {"hint": "Hold toward a wall to slide  •  SPACE to wall-jump  •  dash while hooked to ZIP to the anchor"},
		"7": {"dialog": "prologue_end"},
	},
	"steam": {
		"1": {"hint": "Striped blocks are too slick to grapple. Plan your swings!"},
		"2": {"dialog": "steam_shaft"},
	},
	"garden": {
		"1": {"hint": "Fall off the islands and you'll be carried back (minus a heart)."},
		"2": {"dialog": "garden_mid"},
	},
	"archive": {
		"1": {"hint": "Climb the Archive. Drop through platforms with S + SPACE."},
		"2": {"dialog": "archive_mid"},
	},
	"heart": {
		"1": {"hint": "The Heart of Halcyon."},
		"2": {"dialog": "heart_mid"},
	},
}

## Opening conversation for each chapter (skipped when resuming from a checkpoint).
const CHAPTER_START := {"prologue": "prologue_start", "steam": "steam_start", "garden": "garden_start",
		"archive": "archive_start", "heart": "heart_start"}
