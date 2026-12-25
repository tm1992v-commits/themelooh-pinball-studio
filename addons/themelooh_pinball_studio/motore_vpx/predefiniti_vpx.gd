# SPDX-License-Identifier: GPL-3.0-or-later
# GENERATO da tools/genera_predefiniti_vupiics.py dai file di VUPIICS: NON si modifica a mano.
# I numeri sono il TESTO esatto dei file di VUPIICS (regola 16/12): vedi il commento di ogni gruppo.
class_name PredefinitiVPX

# --- TAVOLO nuovo di VUPIICS: src/assets/blankTable.vpz/table.json (File -> New Table carica questo .vpz).
# (PinTable di codice, src/parts/pintable.h 670-671,690-731: vetro 210/210, pendenze 4.5/6, profilo V10_8;
#  il tavolo NUOVO di VUPIICS carica blankTable.vpz e prende i valori qui sotto.)
const TAVOLO_OVERRIDE_PHYSICS := 0
const TAVOLO_PHYSIC_PROFILE := 1
const TAVOLO_OVERRIDE_PHYSICS_FLIPPER := false
const TAVOLO_GRAVITY := 1.7629847526550293
const TAVOLO_FRICTION := 0.07500000298023224
const TAVOLO_ELASTICITY := 0.25
const TAVOLO_ELASTICITY_FALLOFF := 0.0
const TAVOLO_SCATTER := 0.0
const TAVOLO_DEFAULT_SCATTER := 0.0
const TAVOLO_NUDGE_TIME := 5.0
const TAVOLO_PHYSICS_MAX_LOOPS := -1
const TAVOLO_ANGLE_TILT_MAX := 10.0
const TAVOLO_ANGLE_TILT_MIN := 5.0
const TAVOLO_GLASS_TOP_HEIGHT := 294.1176452636719
const TAVOLO_GLASS_BOTTOM_HEIGHT := 117.64705657958984
const TAVOLO_PLAYFIELD_MATERIAL := "Playfield"
const TAVOLO_DIFFICULTY := 0.20000000298023224

# --- PinTable di codice, src/parts/pintable.cpp 3786-3787 e 3804 (SetLoadDefaults): pendenza e profilo
const PIN_TABLE_SLOPE_MIN := 4.5
const PIN_TABLE_SLOPE_MAX := 6.0
# PhysicProfile::V10_8 = 0 (src/physics/physconst.h 146)
const PIN_TABLE_PROFILE := 0

# --- enum GateType: src/core/generated/vpinball_standalone_i.h 721-726
const CANCELLO_TIPO_GATE_WIRE_W := 1
const CANCELLO_TIPO_GATE_WIRE_RECTANGLE := 2
const CANCELLO_TIPO_GATE_PLATE := 3
const CANCELLO_TIPO_GATE_LONG_PLATE := 4
# AngleMax del pezzo Gate in RADIANTI: src/assets/blankTable.vpz/parts/Gate.json (angle_max)
const CANCELLO_ANGOLO_MAX_RAD := 1.5707963705062866
const CANCELLO_ANGOLO_MIN_RAD := 0.0

# --- pallina e gravita': src/physics/physconst.h 45, 58
const PALLINA_RAGGIO := 25.0  # DEFAULT_BALL_SIZE 25.f
const GRAVITYCONST := 1.81751  # GRAVITYCONST 1.81751f

# --- DefaultPropsWall: src/core/Settings_properties.inl
const MURO_ELASTICITY := 0.3
const MURO_ELASTICITY_FALLOFF := 0.0
const MURO_FRICTION := 0.3
const MURO_SCATTER := 0.0
const MURO_HIT_EVENT := false
const MURO_THRESHOLD := 2.0
const MURO_SLINGSHOT_THRESHOLD := 0.0
const MURO_DROPPABLE := false
const MURO_IS_BOTTOM_SOLID := false
const MURO_HEIGHT_BOTTOM := 0.0
const MURO_HEIGHT_TOP := 50.0
const MURO_SLINGSHOT_FORCE := 80.0
const MURO_COLLIDABLE := true

# --- DefaultPropsRubber: src/core/Settings_properties.inl
const GOMMA_HIT_HEIGHT := 25.0
const GOMMA_HEIGHT_TOP := 25.0
const GOMMA_THICKNESS := 8
const GOMMA_HIT_EVENT := false
const GOMMA_COLLIDABLE := true
const GOMMA_STATIC_RENDERING := true
const GOMMA_ROT_X := 0.0
const GOMMA_ROT_Y := 0.0
const GOMMA_ROT_Z := 0.0
const GOMMA_ELASTICITY := 0.8
const GOMMA_ELASTICITY_FALLOFF := 0.3
const GOMMA_FRICTION := 0.6
const GOMMA_SCATTER := 5.0

# --- DefaultPropsRamp: src/core/Settings_properties.inl
const RAMPA_HEIGHT_BOTTOM := 0.0
const RAMPA_HEIGHT_TOP := 50.0
const RAMPA_WIDTH_BOTTOM := 75.0
const RAMPA_WIDTH_TOP := 60.0
const RAMPA_LEFT_WALL_HEIGHT := 62.0
const RAMPA_RIGHT_WALL_HEIGHT := 62.0
const RAMPA_LEFT_WALL_HEIGHT_VISIBLE := 30.0
const RAMPA_RIGHT_WALL_HEIGHT_VISIBLE := 30.0
const RAMPA_HIT_EVENT := false
const RAMPA_THRESHOLD := 2.0
const RAMPA_COLLIDABLE := true
const RAMPA_WIRE_DIAMETER := 8.0
const RAMPA_WIRE_DISTANCE_X := 38.0
const RAMPA_WIRE_DISTANCE_Y := 88.0
const RAMPA_ELASTICITY := 0.3
const RAMPA_FRICTION := 0.3
const RAMPA_SCATTER := 0.0

# --- DefaultPropsGate: src/core/Settings_properties.inl
const CANCELLO_LENGTH := 100.0
const CANCELLO_HEIGHT_PIVOT := 50.0
const CANCELLO_ROTATION := -90.0
const CANCELLO_SHOW_BRACKET := true
const CANCELLO_COLLIDABLE := true
const CANCELLO_ANGLE_MIN := 0.0
const CANCELLO_TWO_WAY := true
const CANCELLO_ELASTICITY := 0.3
const CANCELLO_FRICTION := 0.02
const CANCELLO_ANTI_FRICTION := 0.985
const CANCELLO_SCATTER := 0.0
const CANCELLO_GRAVITY_FACTOR := 0.25

# --- DefaultPropsHitTarget: src/core/Settings_properties.inl
const BERSAGLIO_LEGACY_MODE := false
const BERSAGLIO_HIT_EVENT := true
const BERSAGLIO_VISIBLE := true
const BERSAGLIO_IS_DROPPED := false
const BERSAGLIO_POSITION_Z := 0.0
const BERSAGLIO_SCALE_X := 32.0
const BERSAGLIO_SCALE_Y := 32.0
const BERSAGLIO_SCALE_Z := 32.0
const BERSAGLIO_ORIENTATION := 0.0
const BERSAGLIO_THRESHOLD := 2.0
const BERSAGLIO_DROP_SPEED := 0.2
const BERSAGLIO_COLLIDABLE := true
const BERSAGLIO_RAISE_DELAY := 100
const BERSAGLIO_ELASTICITY := 0.35
const BERSAGLIO_ELASTICITY_FALLOFF := 0.5
const BERSAGLIO_FRICTION := 0.2
const BERSAGLIO_SCATTER := 5.0

# --- DefaultPropsFlipper: src/core/Settings_properties.inl
const FLIPPER_START_ANGLE := 121.0
const FLIPPER_END_ANGLE := 70.0
const FLIPPER_BASE_RADIUS := 21.5
const FLIPPER_END_RADIUS := 13.0
const FLIPPER_LENGTH := 130.0
const FLIPPER_MAX_DIF_LENGTH := 0.0
const FLIPPER_HEIGHT := 50.0
const FLIPPER_ENABLED := true
const FLIPPER_SCATTER := 0.0
const FLIPPER_STRENGTH := 2200.0
const FLIPPER_EOS_TORQUE := 0.75
const FLIPPER_EOS_TORQUE_ANGLE := 6.0
const FLIPPER_RETURN_STRENGTH := 0.058
const FLIPPER_MASS := 1.0
const FLIPPER_ELASTICITY := 0.8
const FLIPPER_ELASTICITY_FALLOFF := 0.43
const FLIPPER_FRICTION := 0.6
const FLIPPER_RAMP_UP := 3.0

# --- DefaultPropsBumper: src/core/Settings_properties.inl
const BUMPER_RADIUS := 45.0
const BUMPER_HEIGHT_SCALE := 90.0
const BUMPER_RING_SPEED := 0.5
const BUMPER_ORIENTATION := 0.0
const BUMPER_THRESHOLD := 1.0
const BUMPER_HIT_EVENT := true
const BUMPER_COLLIDABLE := true
const BUMPER_FORCE := 15.0
const BUMPER_SCATTER := 0.0

# --- DefaultPropsKicker: src/core/Settings_properties.inl
const BUCA_RADIUS := 25.0
const BUCA_ENABLED := true
const BUCA_HIT_ACCURACY := 0.5
const BUCA_HIT_HEIGHT := 35.0
const BUCA_ORIENTATION := 0.0
const BUCA_FALL_THROUGH := false
const BUCA_LEGACY := true
const BUCA_SCATTER := 0.0

# --- DefaultPropsSpinner: src/core/Settings_properties.inl
const SPINNER_LENGTH := 80.0
const SPINNER_ROTATION := 0.0
const SPINNER_SHOW_BRACKET := true
const SPINNER_HEIGHT := 60.0
const SPINNER_ANGLE_MAX := 0.0
const SPINNER_ANGLE_MIN := 0.0
const SPINNER_VISIBLE := true
const SPINNER_ELASTICITY := 0.3
const SPINNER_ANTI_FRICTION := 0.9879

# --- DefaultPropsTrigger: src/core/Settings_properties.inl
const SENSORE_RADIUS := 25.0
const SENSORE_ROTATION := 0.0
const SENSORE_WIRE_THICKNESS := 0.0
const SENSORE_SCALE_X := 1.0
const SENSORE_SCALE_Y := 1.0
const SENSORE_ENABLED := true
const SENSORE_VISIBLE := true
const SENSORE_HIT_HEIGHT := 50.0
const SENSORE_ANIM_SPEED := 1.0

# --- DefaultPropsPlunger: src/core/Settings_properties.inl
const MOLLA_HEIGHT := 20.0
const MOLLA_WIDTH := 25.0
const MOLLA_Z_ADJUST := 0.0
const MOLLA_STROKE := 80.0
const MOLLA_PULL_SPEED := 5.0
const MOLLA_MECH_PLUNGER := false
const MOLLA_AUTO_PLUNGER := false
const MOLLA_VISIBLE := true
const MOLLA_RELEASE_SPEED := 80.0
const MOLLA_MECH_STRENGTH := 85.0
const MOLLA_PARK_POSITION := 0.5 / 3.0  # (float)(0.5 / 3.0) in Settings_properties.inl
const MOLLA_SCATTER_VELOCITY := 0.0
const MOLLA_MOMENTUM_XFER := 1.0

# --- enum PlungerType (tipo del Plunger): src/core/generated/vpinball_standalone_i.h 678-682
const MOLLA_TIPO_MODERN := 1
const MOLLA_TIPO_FLAT := 2
const MOLLA_TIPO_CUSTOM := 3
const MOLLA_TIPO := 1  # DefaultPropsPlunger.PlungerType = PlungerTypeModern

# --- enum RampType (tipo di rampa): src/core/generated/vpinball_standalone_i.h 670-677
const RAMPA_TIPO_PIATTA := 0
const RAMPA_TIPO_4FILI := 1
const RAMPA_TIPO_2FILI := 2
const RAMPA_TIPO_3FILI_SX := 3
const RAMPA_TIPO_3FILI_DX := 4
const RAMPA_TIPO_1FILO := 5

# --- pistone: src/physics/hitplunger.cpp (PLUNGERHEIGHT, m_mass, fattore dell'impulso di Collide)
const MOLLA_ALTEZZA_URTO := 50.0  # PLUNGERHEIGHT
const MOLLA_MASSA := 30.0  # PlungerMoverObject::m_mass
const MOLLA_IMPULSO := 1.45  # HitPlunger::Collide dot * -1.45f

# GateType predefinito del cancello (DefaultPropsGate.GateType = GateWireW): vpinball_standalone_i.h 722
const CANCELLO_TIPO := 1

# --- enum TriggerShape: src/core/generated/vpinball_standalone_i.h
const SENSORE_TIPO_TRIGGER_NONE := 0
const SENSORE_TIPO_TRIGGER_WIRE_A := 1
const SENSORE_TIPO_TRIGGER_STAR := 2
const SENSORE_TIPO_TRIGGER_WIRE_B := 3
const SENSORE_TIPO_TRIGGER_BUTTON := 4
const SENSORE_TIPO_TRIGGER_WIRE_C := 5
const SENSORE_TIPO_TRIGGER_WIRE_D := 6
const SENSORE_TIPO_TRIGGER_INDER := 7

# --- enum TargetType: src/core/generated/vpinball_standalone_i.h
const BERSAGLIO_TIPO_DROP_TARGET_BEVELED := 1
const BERSAGLIO_TIPO_DROP_TARGET_SIMPLE := 2
const BERSAGLIO_TIPO_HIT_TARGET_ROUND := 3
const BERSAGLIO_TIPO_HIT_TARGET_RECTANGLE := 4
const BERSAGLIO_TIPO_HIT_FAT_TARGET_RECTANGLE := 5
const BERSAGLIO_TIPO_HIT_FAT_TARGET_SQUARE := 6
const BERSAGLIO_TIPO_DROP_TARGET_FLAT_SIMPLE := 7
const BERSAGLIO_TIPO_HIT_FAT_TARGET_SLIM := 8
const BERSAGLIO_TIPO_HIT_TARGET_SLIM := 9

# --- enum KickerType: src/core/generated/vpinball_standalone_i.h
const BUCA_TIPO_KICKER_INVISIBLE := 0
const BUCA_TIPO_KICKER_HOLE := 1
const BUCA_TIPO_KICKER_CUP := 2
const BUCA_TIPO_KICKER_HOLE_SIMPLE := 3
const BUCA_TIPO_KICKER_WILLIAMS := 4
const BUCA_TIPO_KICKER_GOTTLIEB := 5
const BUCA_TIPO_KICKER_CUP2 := 6

const SENSORE_TIPO := 1  # DefaultPropsTrigger.Shape = TriggerWireA
const BERSAGLIO_TIPO := 2  # DefaultPropsHitTarget.TargetType = DropTargetSimple
const BUCA_TIPO := 1  # DefaultPropsKicker.KickerType = KickerHole

# --- materiale fisico: src/parts/Material.h (costruttore Material(), m_fElasticity ecc.)
const MATERIALE_ELASTICITY := 0.0
const MATERIALE_ELASTICITY_FALLOFF := 0.0
const MATERIALE_FRICTION := 0.0
const MATERIALE_SCATTER := 0.0

