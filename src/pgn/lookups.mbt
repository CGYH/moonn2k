// Lookup tables reproduced from canboat@6ce848c6 docs/canboat.json (SchemaVersion 2.8.0).
// Names are the upstream English names; numeric raw values stay authoritative.

///|
pub fn lookup_direction_reference() -> Array[(UInt64, String)] {
  [(0UL, "True"), (1UL, "Magnetic"), (2UL, "Error")]
}

///|
pub fn lookup_direction_rudder() -> Array[(UInt64, String)] {
  [(0UL, "No Order"), (1UL, "Move to starboard"), (2UL, "Move to port")]
}

///|
pub fn lookup_wind_reference() -> Array[(UInt64, String)] {
  [
    (0UL, "True (ground referenced to North)"),
    (1UL, "Magnetic (ground referenced to Magnetic North)"),
    (2UL, "Apparent"),
    (3UL, "True (boat referenced)"),
    (4UL, "True (water referenced)"),
  ]
}

///|
pub fn lookup_iso_control() -> Array[(UInt64, String)] {
  [(0UL, "ACK"), (1UL, "NAK"), (2UL, "Access Denied"), (3UL, "Address Busy")]
}

///|
pub fn lookup_pgn_list_function() -> Array[(UInt64, String)] {
  [(0UL, "Transmit PGN list"), (1UL, "Receive PGN list")]
}

///|
pub fn lookup_system_time() -> Array[(UInt64, String)] {
  [
    (0UL, "GPS"),
    (1UL, "GLONASS"),
    (2UL, "Radio Station"),
    (3UL, "Local Cesium clock"),
    (4UL, "Local Rubidium clock"),
    (5UL, "Local Crystal clock"),
  ]
}

///|
pub fn lookup_controller_state() -> Array[(UInt64, String)] {
  [(0UL, "Error Active"), (1UL, "Error Passive"), (2UL, "Bus Off")]
}

///|
pub fn lookup_equipment_status() -> Array[(UInt64, String)] {
  [(0UL, "Operational"), (1UL, "Fault")]
}

///|
pub fn lookup_magnetic_variation() -> Array[(UInt64, String)] {
  [
    (0UL, "Manual"),
    (1UL, "Automatic Chart"),
    (2UL, "Automatic Table"),
    (3UL, "Automatic Calculation"),
    (4UL, "WMM 2000"),
    (5UL, "WMM 2005"),
    (6UL, "WMM 2010"),
    (7UL, "WMM 2015"),
    (8UL, "WMM 2020"),
    (9UL, "WMM 2025"),
  ]
}

///|
pub fn lookup_water_reference() -> Array[(UInt64, String)] {
  [
    (0UL, "Paddle wheel"),
    (1UL, "Pitot tube"),
    (2UL, "Doppler"),
    (3UL, "Correlation (ultra sound)"),
    (4UL, "Electro Magnetic"),
  ]
}

///|
pub fn lookup_residual_mode() -> Array[(UInt64, String)] {
  [
    (0UL, "Autonomous"),
    (1UL, "Differential enhanced"),
    (2UL, "Estimated"),
    (3UL, "Simulator"),
    (4UL, "Manual"),
  ]
}

///|
pub fn lookup_yes_no() -> Array[(UInt64, String)] {
  [(0UL, "No"), (1UL, "Yes")]
}

///|
pub fn lookup_gnss_mode() -> Array[(UInt64, String)] {
  [(0UL, "1D"), (1UL, "2D"), (2UL, "3D"), (3UL, "Auto")]
}

///|
pub fn lookup_certification_level() -> Array[(UInt64, String)] {
  [(0UL, "Level A"), (1UL, "Level B")]
}

///|
pub fn lookup_device_class() -> Array[(UInt64, String)] {
  [
    (0UL, "Reserved for 2000 Use"),
    (10UL, "System tools"),
    (20UL, "Safety systems"),
    (25UL, "Internetwork device"),
    (30UL, "Electrical Distribution"),
    (35UL, "Electrical Generation"),
    (40UL, "Steering and Control surfaces"),
    (50UL, "Propulsion"),
    (60UL, "Navigation"),
    (70UL, "Communication"),
    (75UL, "Sensor Communication Interface"),
    (80UL, "Instrumentation/general systems"),
    (85UL, "External Environment"),
    (90UL, "Internal Environment"),
    (100UL, "Deck + cargo + fishing equipment systems"),
    (110UL, "Human Interface"),
    (120UL, "Display"),
    (125UL, "Entertainment"),
  ]
}

///|
pub fn lookup_industry_code() -> Array[(UInt64, String)] {
  [
    (0UL, "Global"),
    (1UL, "Highway"),
    (2UL, "Agriculture"),
    (3UL, "Construction"),
    (4UL, "Marine Industry"),
    (5UL, "Industrial"),
  ]
}

///|
pub fn lookup_manufacturer_code() -> Array[(UInt64, String)] {
  [
    (69UL, "ARKS Enterprises"),
    (78UL, "FW Murphy/Enovation Controls"),
    (80UL, "Twin Disc"),
    (85UL, "Kohler Power Systems"),
    (88UL, "Hemisphere GPS"),
    (135UL, "Airmar"),
    (137UL, "Maretron"),
    (140UL, "Lowrance"),
    (144UL, "Mercury Marine"),
    (147UL, "Nautibus Electronic"),
    (148UL, "Blue Water Data"),
    (154UL, "Westerbeke"),
    (157UL, "ISSPRO"),
    (161UL, "Offshore Systems (UK)"),
    (163UL, "Evinrude/BRP"),
    (165UL, "CPAC Systems"),
    (168UL, "Xantrex Technology"),
    (169UL, "Marlin Technologies"),
    (172UL, "Yanmar Marine"),
    (174UL, "Volvo Penta"),
    (176UL, "Carling Technologies Inc. (Moritz Aerospace)"),
    (185UL, "Beede Instruments"),
    (192UL, "Floscan Instrument"),
    (193UL, "Nobeltec"),
    (198UL, "Mystic Valley Communications"),
    (199UL, "Actia"),
    (201UL, "Disenos Y Technologia"),
    (211UL, "Digital Switching Systems"),
    (215UL, "Xintex/Atena"),
    (224UL, "EMMI NETWORK"),
    (228UL, "ZF"),
    (229UL, "Garmin"),
    (233UL, "Yacht Monitoring Solutions"),
    (235UL, "Sailormade Marine Telemetry/Tetra Technology"),
    (243UL, "Eride"),
    (257UL, "Honda Motor"),
    (272UL, "Groco"),
    (273UL, "Actisense"),
    (274UL, "Amphenol LTW Technology"),
    (275UL, "Navico"),
    (283UL, "Hamilton Jet"),
    (285UL, "Sea Recovery"),
    (286UL, "Coelmo SRL Italy"),
    (295UL, "BEP Marine"),
    (304UL, "Empir Bus"),
    (305UL, "NovAtel"),
    (306UL, "Sleipner Motor"),
    (307UL, "MBW Technologies"),
    (315UL, "ICOM"),
    (328UL, "Qwerty"),
    (329UL, "Dief"),
    (341UL, "Boening Automationstechnologie"),
    (345UL, "Korean Maritime University"),
    (351UL, "Thrane and Thrane"),
    (355UL, "Mastervolt"),
    (356UL, "Fischer Panda Generators"),
    (358UL, "Victron Energy"),
    (370UL, "Rolls Royce Marine"),
    (373UL, "Electronic Design"),
    (374UL, "Northern Lights"),
    (378UL, "Glendinning"),
    (381UL, "B & G"),
    (384UL, "Rose Point Navigation Systems"),
    (385UL, "Johnson Outdoors Marine Electronics Inc Geonav"),
    (394UL, "Capi 2"),
    (396UL, "Beyond Measure"),
    (400UL, "Livorsi Marine"),
    (404UL, "ComNav"),
    (409UL, "Chetco"),
    (419UL, "Fusion Electronics"),
    (421UL, "Standard Horizon"),
    (422UL, "True Heading"),
    (426UL, "Egersund Marine Electronics"),
    (427UL, "em-trak Marine Electronics"),
    (431UL, "Tohatsu Co, JP"),
    (437UL, "Digital Yacht"),
    (438UL, "Comar Systems Limited"),
    (440UL, "Cummins"),
    (443UL, "VDO (aka Continental-Corporation)"),
    (451UL, "Parker Hannifin aka Village Marine Tech"),
    (459UL, "Alltek Marine Electronics"),
    (460UL, "SAN GIORGIO S.E.I.N"),
    (466UL, "Veethree Electronics & Marine"),
    (470UL, "SI-TEX Marine Electronics"),
    (471UL, "Sea Cross Marine"),
    (475UL, "GME aka Standard Communications"),
    (476UL, "Humminbird Marine Electronics"),
    (478UL, "Ocean Sat"),
    (481UL, "Chetco Digital Instruments"),
    (493UL, "Watcheye"),
    (499UL, "Lcj Capteurs"),
    (502UL, "Attwood Marine"),
    (503UL, "Naviop S.R.L."),
    (504UL, "Vesper Marine"),
    (510UL, "Marinesoft"),
    (513UL, "Simarine"),
    (517UL, "NoLand Engineering"),
    (518UL, "Transas USA"),
    (529UL, "National Instruments Korea"),
    (530UL, "National Marine Electronics Association"),
    (532UL, "Onwa Marine"),
    (540UL, "Webasto"),
    (571UL, "Marinecraft (South Korea)"),
    (573UL, "McMurdo Group aka Orolia"),
    (578UL, "Advansea"),
    (579UL, "KVH"),
    (580UL, "San Jose Technology"),
    (583UL, "Yacht Control"),
    (586UL, "Suzuki Motor"),
    (591UL, "US Coast Guard"),
    (595UL, "Ship Module aka Customware"),
    (600UL, "Aquatic AV"),
    (605UL, "Aventics"),
    (606UL, "Intellian"),
    (612UL, "SamwonIT"),
    (614UL, "Arlt Tecnologies"),
    (637UL, "Bavaria Yachts"),
    (641UL, "Diverse Yacht Services"),
    (644UL, "Wema U.S.A dba KUS"),
    (658UL, "Shenzhen Jiuzhou Himunication"),
    (688UL, "Rockford"),
    (699UL, "Harman International"),
    (704UL, "JL Audio"),
    (708UL, "Lars Thrane"),
    (715UL, "Autonnic"),
    (717UL, "Yacht Devices"),
    (734UL, "REAP Systems"),
    (735UL, "AEM Performance Electronics"),
    (739UL, "LxNav"),
    (741UL, "Littelfuse, Inc (formerly Carling Technologies)"),
    (743UL, "DaeMyung"),
    (744UL, "Woosung"),
    (748UL, "ISOTTA IFRA srl"),
    (773UL, "Clarion US"),
    (776UL, "HMI Systems"),
    (777UL, "Ocean Signal"),
    (778UL, "Seakeeper"),
    (781UL, "Poly Planar"),
    (785UL, "Fischer Panda DE"),
    (795UL, "Broyda Industries"),
    (796UL, "Canadian Automotive"),
    (797UL, "Tides Marine"),
    (798UL, "Lumishore"),
    (799UL, "Still Water Designs and Audio"),
    (802UL, "BJ Technologies (Beneteau)"),
    (803UL, "Gill Sensors"),
    (811UL, "Blue Water Desalination"),
    (815UL, "FLIR"),
    (824UL, "Undheim Systems"),
    (826UL, "Lewmar"),
    (838UL, "TeamSurv"),
    (844UL, "Fell Marine"),
    (847UL, "Oceanvolt"),
    (862UL, "Prospec"),
    (868UL, "Data Panel"),
    (890UL, "L3 Technologies"),
    (894UL, "Rhodan Marine Systems"),
    (896UL, "Nexfour Solutions"),
    (905UL, "ASA Electronics"),
    (909UL, "Marines Co (South Korea)"),
    (911UL, "Nautic-on"),
    (917UL, "Sentinel"),
    (929UL, "JL Marine Systems"),
    (930UL, "Ecotronix"),
    (944UL, "Zontisa Marine"),
    (951UL, "EXOR International"),
    (962UL, "Timbolier Industries"),
    (963UL, "TJC Micro"),
    (968UL, "Cox Powertrain"),
    (969UL, "Blue Seas"),
    (981UL, "Kobelt Manufacturing"),
    (992UL, "Blue Ocean IOT"),
    (997UL, "Xenta Systems"),
    (999UL, "Signal K"),
    (1004UL, "Ultraflex"),
    (1008UL, "Lintest SmartBoat"),
    (1011UL, "Soundmax"),
    (1020UL, "Team Italia Marine (Onyx Marine Automation s.r.l)"),
    (1021UL, "Entratech"),
    (1022UL, "ITC"),
    (1029UL, "The Marine Guardian"),
    (1047UL, "Sonic"),
    (1051UL, "ProNav"),
    (1053UL, "Vetus Maxwell INC."),
    (1056UL, "Lithium Pros"),
    (1059UL, "Boatrax"),
    (1062UL, "Marol Co ltd"),
    (1065UL, "CALYPSO Instruments"),
    (1066UL, "Spot Zero Water"),
    (1069UL, "Lithionics Battery"),
    (1070UL, "Quick-teck Electronics"),
    (1075UL, "Uniden America"),
    (1083UL, "Nauticoncept"),
    (1084UL, "Shadow-Caster LED lighting"),
    (1085UL, "Wet Sounds"),
    (1088UL, "E-T-A Circuit Breakers"),
    (1092UL, "Scheiber"),
    (1100UL, "Smart Yachts International Limited"),
    (1109UL, "Dockmate"),
    (1114UL, "Bobs Machine"),
    (1118UL, "L3Harris ASV"),
    (1119UL, "Balmar"),
    (1120UL, "Elettromedia"),
    (1127UL, "Electromaax"),
    (1140UL, "Across Oceans Systems"),
    (1145UL, "Kiwi Yachting"),
    (1150UL, "BSB Artificial Intelligence"),
    (1151UL, "Orca Technologies"),
    (1154UL, "TBS Electronics"),
    (1158UL, "Technoton Electroics"),
    (1160UL, "MG Energy Systems"),
    (1169UL, "Sea Machine Robotics"),
    (1171UL, "Vista Manufacturing"),
    (1183UL, "Zipwake"),
    (1186UL, "Sailmon"),
    (1192UL, "Airmoniq Pro Kft"),
    (1194UL, "Sierra Marine"),
    (1200UL, "Xinuo Information Technology (Xiamen)"),
    (1218UL, "Septentrio"),
    (1233UL, "NKE Marine Electronics"),
    (1238UL, "SuperTrack Aps"),
    (1239UL, "Honda Electronics"),
    (1245UL, "Raritan Engineering"),
    (1249UL, "Integrated Power Solutions AG"),
    (1260UL, "Interactive Technologies"),
    (1283UL, "LTG-Tech"),
    (1299UL, "Energy Solutions (UK)"),
    (1300UL, "WATT Fuel Cell"),
    (1302UL, "Pro Mainer"),
    (1305UL, "Dragonfly Energy"),
    (1306UL, "Koden Electronics"),
    (1311UL, "Humphree"),
    (1316UL, "Hinkley Yachts"),
    (1317UL, "Global Marine Management GmbH (GMM)"),
    (1320UL, "Triskel Marine"),
    (1330UL, "Warwick Control Technologies"),
    (1331UL, "Dolphin Charger"),
    (1337UL, "Barnacle Systems"),
    (1348UL, "Radian IoT"),
    (1353UL, "Ocean LED Marine"),
    (1359UL, "BluNav"),
    (1361UL, "OVA (Nantong Saiyang Electronics Co., Ltd)"),
    (1368UL, "RAD Propulsion"),
    (1369UL, "Electric Yacht"),
    (1372UL, "Elco Motor Yachts"),
    (1384UL, "Tecnoseal Foundry S.r.l"),
    (1385UL, "Pro Charging Systems"),
    (1389UL, "EVEX"),
    (1398UL, "Gobius Sensor Technology"),
    (1403UL, "Arco Marine"),
    (1408UL, "Lenco Marine"),
    (1413UL, "Naocontrol"),
    (1417UL, "Revatek"),
    (1438UL, "Aeolionics"),
    (1439UL, "PredictWind"),
    (1440UL, "Egis Mobile Electric"),
    (1445UL, "Starboard Yacht Group"),
    (1446UL, "Roswell Marine"),
    (1451UL, "ePropulsion (Guangdong ePropulsion Technology Ltd.)"),
    (1452UL, "Micro-Air"),
    (1453UL, "Vital Battery"),
    (1458UL, "Ride Controller"),
    (1460UL, "Tocaro Blue"),
    (1461UL, "Vanquish Yachts"),
    (1471UL, "FT Technologies"),
    (1478UL, "Alps Alpine"),
    (1481UL, "E-Force Marine"),
    (1482UL, "CMC Marine"),
    (1483UL, "Nanjing Sandemarine Information Technology"),
    (1850UL, "Teleflex Marine (SeaStar Solutions)"),
    (1851UL, "Raymarine"),
    (1852UL, "Navionics"),
    (1853UL, "Japan Radio"),
    (1854UL, "Northstar Technologies"),
    (1855UL, "Furuno"),
    (1856UL, "Trimble"),
    (1857UL, "Simrad"),
    (1858UL, "Litton"),
    (1859UL, "Kvasar"),
    (1860UL, "MMP"),
    (1861UL, "Vector Cantech"),
    (1862UL, "Yamaha Marine"),
    (1863UL, "Faria Instruments"),
  ]
}

///|
pub fn lookup_yes_no_1bit() -> Array[(UInt64, String)] {
  lookup_yes_no()
}
