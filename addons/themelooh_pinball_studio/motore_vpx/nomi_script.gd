# SPDX-License-Identifier: GPL-3.0-or-later
## Nomi e tipi dell'API di script di VPX usati da script_tavolo_vpx.gd: costanti dell'oggetto globale (nome in
## minuscolo -> intero), tipo COM del valore dei membri dei pezzi (membro -> "str"|"bool"|"i4"|"r4") e nome della
## classe di ogni pezzo (per TypeName). Nomi composti da regole (gruppi contati da una partenza, animazioni delle
## luci seq...on/off) e tipi per nome del membro con le eccezioni per pezzo, non un elenco per ogni pezzo.
## Tutto statico: le tabelle si costruiscono una volta e restano.
extends RefCounted

## Costanti: [partenza, "nomi separati da spazio"] (incremento di 1 per nome, nell'ordine).
const _GRUPPI := [
	[0, "lightstateoff lightstateon lightstateblinking"],
	[0, "imagealignworld imagealigntopleft imagealigncenter"],
	[0, "imagemodeworld imagemodewrap"],
	[0, "shapecircle shapecustom"],
	[0, "triggernone triggerwirea triggerstar triggerwireb triggerbutton triggerwirec triggerwired triggerinder"],
	[0, "ramptypeflat ramptype4wire ramptype2wire ramptype3wireleft ramptype3wireright ramptype1wire"],
	[1, "plungertypemodern plungertypeflat plungertypecustom"],
	[-1, "default off on"],
	[1, "droptargetbeveled droptargetsimple hittargetround hittargetrectangle hitfattargetrectangle hitfattargetsquare droptargetflatsimple hitfattargetslim hittargetslim"],
	[1, "gatewirew gatewirerectangle gateplate gatelongplate"],
	[0, "textalignleft textaligncenter textalignright"],
	[0, "decaltext decalimage"],
	[0, "autosize autowidth manualsize"],
	[0, "kickerinvisible kickerhole kickercup kickerholesimple kickerwilliams kickergottlieb kickercup2"],
	[1000, "seqalloff seqallon seqblinking seqrandom"],
]

## Animazioni delle luci: ogni nome in "...." prende due numeri di fila, prima ...on poi ...off, con il prefisso
## davanti; la numerazione parte da 1 e dopo l'ultima animazione viene seqlastdynamic.
const _SEQ_GRUPPI := [
	["seq", "up down right left"],
	["seqdiag", "upright upleft downright downleft"],
	["seqmiddle", "outhoriz inhoriz outvert invert"],
	["seqstripe", "1horiz 2horiz 1vert 2vert"],
	["seqhatch", "1horiz 2horiz 1vert 2vert"],
	["seqcircle", "out in"],
	["seqclock", "right left"],
	["seqradar", "right left"],
	["seqwiper", "right left"],
	["seqfan", "leftup leftdown rightup rightdown"],
	["seqarc", "bottomleftup bottomleftdown bottomrightup bottomrightdown topleftup topleftdown toprightup toprightdown"],
	["seqscrew", "right left"],
]

## Tipi COM: quattro elenchi di nomi di membro separati da spazio, uno per tipo.
const _MEMBRI_STR := "backdropimage_dt backdropimage_fs backdropimage_fss ballfrontdecal ballimage basematerial blinkpattern capmaterial collection colorgradeimage environmentimage filename filter frontdecal getcustomparam gettextfile image imagea imageb material musicdirectory name normalmap physicsmaterial platformbits platformcpu platformos playfieldmaterial reflectionprobe refractionprobe ringmaterial rubbermaterial scriptsdirectory setting sideimage sidematerial skirtmaterial slingshotmaterial sound surface tablesdirectory text tipshape topmaterial userdirectory"
const _MEMBRI_BOOL := "accelerometer accelnormalmount addblend autoplunger backdropimageapplynightday backfacesenabled balldecalmode basevisible bulb candrop capvisible collidable decalmode disabled disablelighting disablestaticprerendering displaytexture dmd drawtexturesinside enabled enabledecals enabledepthmask enableemreels enableshowineditor enableskirtanimation enablestaticrendering fallthrough flipbookanimation forcereflection getinplaystatebool globalalphaacc globaldaynight globalstereo3d hashitevent hasverticaltext haswallimage imagemode isbottomsolid isdropped istoy istransparent legacy legacymode mechplunger objectspacenormalmap open overridephysicsflippers overwritephysics plungerfilter reflectelementsonplayfield reflectionenabled ringvisible showbracket showbulbmesh showdt showfss showreflectiononball sidevisible skirtvisible slingshotanimation staticbulbmesh timerenabled twoway useimagegrid visible"
const _MEMBRI_I4 := "addblendmode addcreditkey addcreditkey2 amount animframes backcolor backdropcolor ballcntover blinkinterval centertiltkey color colorfull count deadzone destroyball detaillevel exitgame fader fontcolor frameindex gametime getplayerhwnd id imagespergridrow interval joycustomkey leftflipperkey leftmagnasave lefttiltkey light0emission lightambient lockbarkey mechanicaltilt motiondevice nightday opacity physicslooptime playfieldreflectionstrength plungerkey plungernormalize pushnotification raisedelay renderingmode rightflipperkey rightmagnasave righttiltkey shadows sidecolor sides stagedleftflipperkey stagedrightflipperkey startgamekey systemtime tableadaptivevsync tablemusicvolume tablesoundvolume thickness timerinterval trailstrength updateinterval version versionmajor versionminor versionrevision vpxactionkey windowheight windowwidth yieldtime"
const _MEMBRI_R4 := "accelerometerangle anglemax anglemin angmomx angmomy angmomz angvelx angvely angvelz animspeed aoscale ballplayfieldreflectionscale baseradius blenddisablelighting blenddisablelightingfrombelow bloomstrength bulbhaloheight bulbintensityscale bulbmodulatevsadd centerx centery closeangle collisionreductionfactor currentangle currentanimoffset currentringoffset damping defaultbulbintensityscale defaultscatter depthbias dropspeed edgefactorui elasticity elasticityfalloff endangle endradius environmentemissionscale eostorque eostorqueangle fadespeeddown fadespeedup falloff falloffpower fieldofview filamenttemperature firespeed flipperradiusmin force friction getinplayintensity getinplaystate glassheight globaldifficulty gravity gravityfactor height heightbottom heightscale heighttop hitaccuracy hitheight hitthreshold inclination intensity intensityscale layback leftwallheight length lightemissionscale lightheight lightrange mass maxseparation mechstrength modulatevsadd momentumxfer nudgetime objrotx objroty objrotz offset openangle option orientation parkposition playfieldreflectionscale position pullspeed radius rampup range reels return rightwallheight ringdiam ringdropoffset ringgap ringspeed ringwidth roddiam rotandtra0 rotandtra1 rotandtra2 rotandtra3 rotandtra4 rotandtra5 rotandtra6 rotandtra7 rotandtra8 rotation rotx roty rotz rubberheight rubberthickness rubberwidth scalebulbmesh scalex scaley scalez scatter scattervelocity size_x size_y size_z slingshotstrength slingshotthreshold slopemax slopemin spacing springdiam springendloops springgauge springloops ssrscale startangle state steps strength stroke tableheight threshold transmissionscale transx transy transz velx vely velz visibleleftwallheight visiblerightwallheight width widthbottom widthtop wirediameter wiredistancex wiredistancey wirethickness x xlatex xlatey xlatez y z zadjust zpd"

## Classi dei pezzi: nome del pezzo (minuscolo) -> nome per TypeName; gli altri prendono la maiuscola iniziale.
const _PEZZI_CLASSE := "ball bumper collection decal dispreel flasher flipper gate globale hittarget kicker light lightseq partgroup plunger primitive ramp rubber spinner surface table textbox timer trigger wall"
const _CLASSI_SPECIALI := {
	"ball": "IBall", "dispreel": "DispReel", "globale": "TableGlobal", "hittarget": "HitTarget",
	"lightseq": "LightSeq", "partgroup": "PartGroup", "surface": "Wall",
}

static var _costanti_fatte := {}
static var _tipi_fatti := {}
static var _classi_fatte := {}


static func costanti() -> Dictionary:
	if _costanti_fatte.is_empty():
		for g in _GRUPPI:
			var n: int = int(g[0])
			for nome in str(g[1]).split(" ", false):
				_costanti_fatte[String(nome)] = n
				n += 1
		var numero := 1
		for sg in _SEQ_GRUPPI:
			var prefisso := str(sg[0])
			for anim in str(sg[1]).split(" ", false):
				_costanti_fatte[prefisso + str(anim) + "on"] = numero
				_costanti_fatte[prefisso + str(anim) + "off"] = numero + 1
				numero += 2
		_costanti_fatte["seqlastdynamic"] = numero
	return _costanti_fatte


static func _tabella_tipi() -> Dictionary:
	if _tipi_fatti.is_empty():
		for coppia in [["str", _MEMBRI_STR], ["bool", _MEMBRI_BOOL], ["i4", _MEMBRI_I4], ["r4", _MEMBRI_R4]]:
			var tipo := str(coppia[0])
			for nome in str(coppia[1]).split(" ", false):
				_tipi_fatti[String(nome)] = tipo
	return _tipi_fatti


## Tipo COM del valore del membro per il pezzo indicato ("str"|"bool"|"i4"|"r4"), "" se sconosciuto.
static func tipo_di(pezzo: String, membro: String) -> String:
	var p := pezzo.to_lower()
	if p == "":
		return ""
	var m := membro.to_lower()
	if p == "primitive" and m == "opacity":
		return "r4"
	if p == "hittarget" and m == "isdropped":
		return "i4"
	return str(_tabella_tipi().get(m, ""))


static func quanti_membri() -> int:
	return _tabella_tipi().size()


## Nome della classe del pezzo per TypeName ("" se il pezzo non è conosciuto).
static func nome_classe(pezzo: String) -> String:
	if _classi_fatte.is_empty():
		for nome in _PEZZI_CLASSE.split(" ", false):
			var n := String(nome)
			_classi_fatte[n] = n.substr(0, 1).to_upper() + n.substr(1)
		for k in _CLASSI_SPECIALI:
			_classi_fatte[k] = _CLASSI_SPECIALI[k]
	return str(_classi_fatte.get(pezzo.to_lower(), ""))
