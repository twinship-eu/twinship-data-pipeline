# TwinShip Ontology - Model Directory

This directory contains the TwinShip ontology organized in a **modular architecture** with a foundation layer and domain-specific modules.

## Architecture Overview

```
twinship-core.ttl (complete aggregate; imports the five modules)    ← Import this for the full ontology
│
├─ modules/statistics.ttl          → operational-context, operational-modes, weather-conditions, base
├─ modules/operational-context.ttl → vessel, operational-modes, weather-conditions, base
├─ modules/vessel.ttl              → base
├─ modules/weather-conditions.ttl  → base
└─ modules/operational-modes.ttl   → base

twinship-base.ttl                  → twinship-qudt-vocabulary, IDO, PAV, QUDT vocabularies
twinship-qudt-vocabulary.ttl       → QUDT schema and vocabularies
```

**Import dependency summary:**
- `vessel`, `weather-conditions`, `operational-modes` each import only `twinship-base`
- `operational-context` imports `twinship-base` + `operational-modes` + `weather-conditions` + `vessel`
- `statistics` imports `twinship-base` + `operational-modes` + `operational-context` + `weather-conditions`
- No circular dependencies — the graph is a strict DAG

## Directory Structure

```
model/                          # Source ontology files (version controlled)
├── twinship-base.ttl           # Foundation ontology (base classes, properties)
├── twinship-core.ttl           # Complete aggregate (imports base + all modules)
├── twinship-qudt-vocabulary.ttl # QUDT quantity/unit families (imported by base)
├── modules/                    # Domain-specific modules
│   ├── vessel.ttl              # Vessels, engines, propulsion, fuel, gearbox
│   ├── weather-conditions.ttl  # Weather and wind condition classes
│   ├── operational-modes.ttl   # Categorical operating states, engine modes, draft/trim modes
│   ├── operational-context.ttl # Voyages, ports, profiles, observations, summaries
│   └── statistics.ttl          # Estimation, prediction, statistical models (model cards)
├── external/                   # External ontology dependencies
│   ├── IDO_20240503.ttl        # ISO 15926-14 upper ontology
│   ├── PAV-simplified.ttl      # Provenance, Authoring and Versioning
│   └── SCHEMA_QUDT-simplified.ttl
├── vocabularies/               # QUDT vocabularies
│   ├── VOCAB_QUDT-QUANTITY-KINDS-simplified.ttl
│   └── VOCAB_QUDT_UNIT2-simplified.ttl
└── catalog-v001.xml            # Protégé catalog for URI resolution

build/                          # Auto-generated build artifacts (gitignored)
├── twinship-core-complete.ttl          # All modules merged
├── twinship-core-complete-viz.ttl      # Merged + domain/range for viz
└── twinship-core-complete-docs-viz.ttl # Filtered + viz for documentation
```

## File Descriptions

### Core Files

1. **twinship-base.ttl** - **Foundation Layer**
   - Base classes: `TwinShipInanimatePhysicalObject`, `EnergySystem`
   - Base properties: `TwinShipDataProperties`, `twinshipObjectProperties`
   - Object properties: `componentOf`, `hasComponent`, `ownedBy`
   - Organizational classes: `Organization`, `Fleet`, `Pms`
   - IDO extensions and annotations
   - **Import this + specific modules for modular development**

2. **twinship-core.ttl** - **Complete Aggregate**
   - Minimal file that imports `twinship-base` + all domain modules
   - Provides the complete TwinShip ontology
   - Intentionally kept minimal (no package tiers/variants); write your own small aggregate for a custom subset
   - **Import this for the full ontology**

### Domain Modules

3. **modules/vessel.ttl**
   - Vessel types: `VesselSystem`, `RoRo`, `RoPax`, `Tanker`
   - Hull properties: displacement, draft (aft, fore, mid port/starboard), depth of water; observed draft, trim and displacement (`twBowDraftInM`, `twSternDraftInM`, `twMeanDraftInM`, `twTrimInM`, `twDisplacementInMT`, ...)
   - Engine systems: `EngineSystem` (with `twEngineModeCount`), `MainEngineSystem`, `AuxiliaryEngineSystem`
   - Engine types: `DieselEngine`, `FourStroke`, `TwoStroke`, `Boiler` (with subclass `CompositeExhaustGasBoiler`)
   - Propulsion: `PropellerSystem`, `CPP`, `FPP`
   - Transmission: `GearboxSystem`, `DirectDrive`, `Reduction`, `TISO`
   - Power: `ShaftGeneratorSystem`, `RGShaftGenerator`, `PTO`
   - Equipment: `Maneuvering`, `EmergencyEquipment`
   - Fuel: `Fuel` class + named individuals `:AMM` (Ammonia), `:BF` (Bio-fuel), `:HFO` (Heavy fuel oil), `:MDO` (Marine diesel oil), `:MGO` (Marine gas oil)
   - 130+ engine and vessel properties
   - Imports: `twinship-base`

4. **modules/weather-conditions.ttl** — TwinShip-native weather and wind condition module
   - Classes: `WeatherCondition` (subClassOf `TwinShipQuality`); `WindCondition`, `WaveCondition`, `CurrentCondition` (subClassOf `WeatherCondition`)
   - Object properties: `hasWeatherCondition` (subPropertyOf `hasQuality`); `hasWindCondition`, `hasWaveCondition`, `hasCurrentCondition`
   - Data properties: `twWindSpeedInKnots`, `twWindDirectionInDegrees`, `twSeaHeightInMeters`, `twSwellHeightInMeters`, `twSeaDirectionInDegrees`, `twSwellDirectionInDegrees`, `twCurrentDirectionInDegrees` (`xsd:decimal`)
   - Does **not** import VesselAI, DUL, GeoSPARQL, or OWL-Time
   - IRI: `https://twin-ship.eu/twinship/weather-conditions`
   - Imports: `twinship-base`

5. **modules/operational-modes.ttl** — Canonical module for categorical modes and states
   - Operating states: `OperatingState` with individuals `CruiseState`, `PortState`, `MaintenanceLayupState`, `ManeuveringState`, `DriftState`, `UnknownOperatingState`
   - Engine modes: `EngineMode` (no individuals in this module — vessel-/engine-specific, instantiated per engine in instance data; engine declares its roster via `hasEngineMode` and count via `twEngineModeCount`). Each mode carries kW bounds (`twEngineModeLowerBoundInKW`, `twEngineModeLowerBoundVariationInKW`, `twEngineModeUpperBoundInKW`) and optional engine RPM bounds (`twEngineModeLowerBoundInRevPerMin`, `twEngineModeUpperBoundInRevPerMin`); the bounds are the contract and model-internal parameters (e.g. mean/deviation) are not stored. `EngineSpeedBin` (no individuals in this module — vessel-/engine-specific, instantiated per vessel/engine in instance data), linked via `hasEngineSpeedBin`
   - Draft modes: `DraftMode`, `TrimMode` (no individuals in this module — vessel-/fleet-specific, instantiated in instance data); `DraftTrimMode` composed from `hasDraftMode`/`hasTrimMode` (qualified cardinality 1 each), no fixed enumerated individuals (populated per vessel/fleet, same pattern as `VesselSpeedBin`). Draft ranges via `twDraftModeLowerBoundInM`, `twDraftModeUpperBoundInM` and optional `twDraftModeReferenceDraftInM`; trim ranges via `twTrimModeLowerBoundInM`, `twTrimModeUpperBoundInM` (aft minus forward draft, positive = stern trim, as `twTrimInM`)
   - Speed reference: `SpeedReference` with individuals `SOG`, `STW`; `hasSpeedReference` is required (exactly one) on every `VesselSpeedBin` instance
   - Object properties: `hasOperatingState`, `hasEngineMode`, `hasDraftMode`, `hasTrimMode`, `hasDraftTrimMode`, `hasSpeedReference`, `hasEngineSpeedBin`
   - All mode/state classes extend `TwinShipQuality`
   - IRI: `https://twin-ship.eu/twinship/operational-modes`
   - Imports: `twinship-base`

6. **modules/operational-context.ttl** — Canonical module for operational context and voyage data
   - Process classes: `Voyage`, `VoyageLeg` (extend `TwinShipProcess`); `Route`, `Port` (extend `TwinShipInformationObject`)
   - Statistical/profile classes: `OperationalProfile`, `VesselSpeedBin`, `FrequencyDistribution`, `FuelConsumptionSummary`, `FuelConsumptionEstimate`, `FuelConsumptionGapAnalysis`, `PerformanceDeviation`
   - Observation class: `FuelConsumptionObservation` (extends `TwinShipQuality`)
   - Object properties: voyage structure, profile/statistics, fuel, context links
   - Data properties: voyage times/IDs, state statistics, engine observations, speed bins, fuel consumption
   - IRI: `https://twin-ship.eu/twinship/operational-context`
   - Imports: `twinship-base`, `operational-modes`, `weather-conditions`, `vessel`

7. **modules/statistics.ttl** — TwinShip-native estimation, prediction, and statistical model concepts
   - Statistical classes: `VesselPerformanceStatistics`, `VesselPerformanceModel`
   - Prediction/estimation: `Prediction`, `PredictionProcess`, `PredictionResult`, `Estimation`, `EstimationProcess`, `Assumption`, `FeatureContribution`
   - Observation: `Observation`, `ObservableQuality`, `ObservationResult` (aligned to the W3C SOSA vocabulary)
   - Model Card documentation classes (aligned to the OBO Model Card Report Ontology, MCRO): `ModelCard`, `ModelDetailSection`, `ConsiderationInformationSection`, `ModelParameterSection`, `ResultSection`, `DatasetInformationSection`, `TrainingData`, `EvaluationData`, and related sections
   - Model Card data properties (`tw` convention): `twAlgorithm`, `twConfidenceIntervalValue`, `twMetricValue`, `twEvaluationSlice`, `twDocumentationSummary`
   - Does **not** import VesselAI or DUL
   - IRI: `https://twin-ship.eu/twinship/statistics`
   - Imports: `twinship-base`, `operational-modes`, `operational-context`, `weather-conditions`

8. **twinship-qudt-vocabulary.ttl** — QUDT quantity and unit family classes (Nexus advanced pattern)
   - Adds **22 quantity kind families** (Power, Energy, RotationalVelocity, Speed, Mass, MassFlowRate, MassDensity, MassRatio, SpecificEnergy, Temperature, Length, Angle, Pressure, VolumeFlowRate, Volume, Torque, Force, ElectricPotential, ElectricCurrent, Frequency, Time, DimensionlessRatio)
   - Per family: `TwinShipQuantityKindFor[X]`, `TwinShipUnitFor[X]`, `TwinShipQuantityValue[X]`, `TwinShipQuantity[X]` classes
   - Per family: `hasQuantity[X]` object property (`rdfs:subPropertyOf qudt:hasQuantity`)
   - QUDT unit and quantity kind individuals typed as family members
   - Imported by `twinship-base.ttl`; available to all domain modules automatically
   - Domain class restrictions (`owl:someValuesFrom` on `hasQuantity[X]`) are declared in each domain module alongside the class and its XSD data properties
   - **Coexistence policy**: existing `tw`-prefixed `owl:DatatypeProperty` declarations with XSD ranges are retained in source modules. QUDT object properties provide semantic grounding; XSD data properties provide SPARQL query access.
   - IRI: `https://twin-ship.eu/twinship/qudt-vocabulary`
   - Imports: QUDT schema + vocabulary files only (no twinship module imports)

## Import Patterns

### For Complete Ontology (Most Users)

```turtle
@prefix owl: <http://www.w3.org/2002/07/owl#> .
@prefix tws: <https://twin-ship.eu/> .

<http://example.org/myOntology> a owl:Ontology ;
    owl:imports <https://twin-ship.eu/twinship/core> .  # Gets everything
```

**Design principle:** `twinship-core.ttl` is intentionally kept minimal — a pure aggregate with no classes or properties of its own, just an `owl:imports` list. It is not meant to be extended with package tiers or variants. If `core` imports more than a given use case needs (e.g. you only want vessel structure, not the full operational/statistics stack), write your own small aggregate file importing exactly `twinship-base` plus the modules you need, following the "For Modular Development" pattern below, rather than requesting a new official subset be added here.

### For Modular Development

```turtle
@prefix owl: <http://www.w3.org/2002/07/owl#> .

<http://example.org/myVesselExtension> a owl:Ontology ;
    owl:imports <https://twin-ship.eu/twinship/base>,      # Foundation
                <https://twin-ship.eu/twinship/vessel> .    # Just vessel module
```

### For New TwinShip Modules

```turtle
@prefix owl: <http://www.w3.org/2002/07/owl#> .

<https://twin-ship.eu/twinship/myNewModule> a owl:Ontology ;
    owl:imports <https://twin-ship.eu/twinship/base> .  # Only import base
```

## Design Pattern

TwinShip uses **OWL restriction-based modelling**: property usage on classes is declared with `owl:someValuesFrom` restrictions on the class rather than `rdfs:domain` on the property. `rdfs:range` is required on all properties. `rdfs:domain` assertions are never written manually — they are synthesized by the build pipeline from the restriction patterns for WIDOCO/WebVOWL compatibility.

`tests/test_repository_rules.py` enforces this: no `rdfs:domain` in `model/` sources, and every TwinShip property that is not a superproperty has a class restriction.

### QUDT Quantities and Units

TwinShip follows the **Nexus advanced pattern** (see `model/nexus-core-advanced.ttl` in the sibling `Nexus-main` repository; not vendored here) for representing quantities and units via QUDT. The vocabulary file `model/twinship-qudt-vocabulary.ttl` provides:

- 22 quantity kind families, each with `TwinShipQuantityKindFor[X]`, `TwinShipUnitFor[X]`, `TwinShipQuantityValue[X]`, `TwinShipQuantity[X]` classes
- `hasQuantity[X]` object properties (`rdfs:subPropertyOf qudt:hasQuantity`) for each family

`twinship-qudt-vocabulary.ttl` is imported by `twinship-base.ttl`, so the family classes and properties are available to all domain modules automatically. Each domain module (`vessel.ttl`, `operational-context.ttl`, `weather-conditions.ttl`, `operational-modes.ttl`) declares its own `owl:someValuesFrom` restrictions linking its classes to the applicable quantity families — co-located with the class and XSD data property declarations in that module.

The existing `tw`-prefixed `owl:DatatypeProperty` declarations (with `rdfs:range xsd:double` / `xsd:decimal`) are retained for SPARQL query compatibility. This dual-layer design is explicit project policy:
- **QUDT layer**: semantic grounding, unit disambiguation, standards alignment
- **XSD layer**: efficient literal-based SPARQL queries

### Why not rdfs:domain?

`rdfs:domain :hasQuality :VesselSystem` would cause a reasoner to infer that *any* subject of `:hasQuality` is a `:VesselSystem`, including `VoyageLeg` or `Port`. Restrictions are scoped to the class they are declared on, so they express intent without triggering global inference.

### Pattern

Every class in every module must declare `rdfs:subClassOf` restrictions for all object and data properties characteristic of it. Use `owl:someValuesFrom` for both; use `owl:onClass` + `owl:qualifiedCardinality` only where exactly one value is required (e.g. `DraftTrimMode.hasDraftMode`):

```turtle
:MyClass a owl:Class ;
    rdfs:subClassOf :TwinShipQuality ,
        [ a owl:Restriction ;
          owl:onProperty :hasRelatedThing ;
          owl:someValuesFrom :RelatedClass ],
        [ a owl:Restriction ;
          owl:onProperty :twMyDataProperty ;
          owl:someValuesFrom xsd:decimal ] .
```

What Protégé shows as "subclass of `twinship my data property`" is one of these anonymous restriction classes — not a direct class-to-property relationship. The build script `generate_viz_ontology.py` reads these restrictions (`someValuesFrom`, `allValuesFrom`, qualified-cardinality `onClass`, and `owl:unionOf` fillers) to synthesize `rdfs:domain` in the visualization output; a missing restriction means the property will not appear in the WebVOWL graph.

### Concrete example (from vessel.ttl)

```turtle
:Boiler rdfs:subClassOf
    [ a owl:Restriction ; owl:onProperty :consume             ; owl:someValuesFrom :Fuel        ],
    [ a owl:Restriction ; owl:onProperty :twBoilerPowerMaxInKW ; owl:someValuesFrom xsd:double   ],
    [ a owl:Restriction ; owl:onProperty :twBoilerMassInKgPerHr ; owl:someValuesFrom xsd:double  ] .
```

To generate visualization and documentation from the source ontology:

```bash
# Full website generation (documentation + WebVOWL visualization)
./scripts/generate_website.sh --verbose

# Individual steps
uv run python scripts/merge_modules.py --catalog model/catalog-v001.xml model/twinship-core.ttl build/twinship-core-complete.ttl
uv run python scripts/generate_viz_ontology.py --auto build/twinship-core-complete.ttl
```

## Naming Conventions

All TwinShip entities share a single flat namespace (`https://twin-ship.eu/twinship#`, prefix `:`). Module origin is not encoded in the IRI — it is determined by the file containing the declaration.

### Classes

| Sub-pattern | Convention | Examples |
|---|---|---|
| Foundation / base | `TwinShip` + PascalCase | `:TwinShipQuality`, `:TwinShipProcess`, `:TwinShipInanimatePhysicalObject` |
| Domain-specific | Plain PascalCase | `:VesselSystem`, `:OperatingState`, `:Voyage`, `:WeatherCondition` |
| Industry acronyms | ALL-CAPS | `:CPP`, `:FPP`, `:PTO`, `:RoPax` |

The `TwinShip` prefix marks a class as a broad reusable base. All domain-specific classes extend one of these bases and drop the prefix.

### Object Properties

All object properties use **lowerCamelCase**. The dominant idiom is `has<Thing>`. The property hierarchy root anchor (`:twinshipObjectProperties`) is the only object property that carries the `twinship` prefix.

```turtle
:hasOperatingState, :hasWeatherCondition, :followsRoute, :summarisesVoyage
```

### Data Properties

All data properties use the **`tw` prefix** (two-character lowercase abbreviation of "twinship"), followed by an UpperCamelCase descriptive name, with an optional unit suffix.

```
:tw<DescriptiveName>[In<Unit>]
```

**Examples:**

| Property | Range | Notes |
|---|---|---|
| `:twBoilerPowerMaxInKW` | `xsd:double` | Unit suffix `InKW` |
| `:twVoyageDurationInHours` | `xsd:decimal` | Unit suffix `InHours` |
| `:twWindSpeedInKnots` | `xsd:decimal` | Unit suffix `InKnots` |
| `:twVoyageIdentifier` | `xsd:string` | No unit suffix (string identifier) |
| `:twVoyageEstimatedStartTime` | `xsd:dateTime` | No unit suffix (temporal) |
| `:twRecordCount` | `xsd:integer` | No unit suffix (dimensionless count) |

**Unit suffix conventions** (from `vessel.ttl`):
- `InM` — metres; `InKW` — kilowatts; `InMT` — metric tonnes; `InDegC` — degrees Celsius
- `InRevPerMin` — RPM; `KgPerHr` — kg/hr; `KJPerKg` — kJ/kg
- Omit suffix for dimensionless ratios, counts, string identifiers, and `xsd:dateTime` properties

**`rdfs:label`** for data properties must be a sentence-case descriptive name (first letter capitalised, no namespace prefix), matching the established pattern in `vessel.ttl`:
```turtle
:twVoyageDurationInHours  rdfs:label "Voyage duration in hours" .
:twWindSpeedInKnots     rdfs:label "Wind speed in knots"@en .
```

**Unknown values** are left out: if a value is unknown, the triple is not asserted. Do not use sentinel values such as `-1`; they can be valid measurements (angles, temperatures) and distort aggregates. The SHACL shapes in `shapes/` reject `-1` where it is not a valid value.

### Standards Traceability for Data Properties

Data property names should ideally be traceable to a recognised maritime standard. The **preference is IMO** (publicly accessible) over **ISO** (closed standard, requires purchase). When a property corresponds to a standard definition, annotate it with all four of the following triples:

| Annotation | Purpose | Example |
|---|---|---|
| `skos:notation` | Standard's identifier code | `"IMO0670"`, `"ME_AIR_PRS"` |
| `skos:altLabel` | Standard's name for the concept | `"Fuel consumed, by Main Engine"` |
| `dcterms:description` | The standard's definition | IMO: verbatim; ISO: in our own words |
| `dcterms:source` | Source URI | `<https://www.imo.org/>` or `<https://www.iso.org/>` |

**IMO example** (`dcterms:source <https://www.imo.org/>`):
```turtle
:twFuelConsumptionTotalInMT a owl:DatatypeProperty ;
    rdfs:label "Fuel consumption total in MT" ;
    rdfs:comment "Total fuel consumption in metric tons." ;
    skos:notation "IMO0670" ;
    skos:altLabel "Fuel consumed, by Main Engine" ;
    dcterms:description "Fuel consumed by Main Engine, measured in metric tons since last reporting." ;
    dcterms:source <https://www.imo.org/> ;
    rdfs:range xsd:double ;
    rdfs:subPropertyOf :TwinShipDataProperties .
```

**ISO example** (`dcterms:source <https://www.iso.org/>`). ISO text may not be released under CC BY 4.0, so for ISO `dcterms:description` holds the definition in our own words, not the verbatim text; ISO is cited in general because its standards are not openly accessible:
```turtle
:twInletAirPressureMaxInHPa a owl:DatatypeProperty ;
    rdfs:label "Inlet air pressure max in hPa" ;
    rdfs:comment "Maximum inlet air pressure in hectopascals." ;
    skos:notation "ME_AIR_PRS" ;
    skos:altLabel "Main Engine Air Pressure" ;
    dcterms:description "Air pressure at the main engine's air supply, for combustion or other uses, taken at the measuring point specified for the engine's air system." ;
    dcterms:source <https://www.iso.org/> ;
    rdfs:subPropertyOf :twPressureMaxInHPa .
```

Properties without a matching standard need no `skos:notation` / `skos:altLabel` / `dcterms:description` / `dcterms:source` — `rdfs:label` and `rdfs:comment` are sufficient for those.

**IMO Compendium reference:** A CSV of all 1,206 IMO Compendium BBIE data elements (FAL.5/Circ.56) is generated locally at `model/external/imo/imo_compendium_all.csv` by `scripts/extract_imo_compendium.py` (columns: `imo_code`, `name`, `definition`, `format`). It is gitignored because the IMO terms of use do not permit redistribution under an open licence. Use `scripts/extract_imo_compendium.py --match-ttl model/modules/vessel.ttl` to generate ranked candidate matches for unlinked properties into `data/imo_candidates.csv`.

### Named Individuals

| Sub-pattern | Convention | Examples |
|---|---|---|
| Descriptive names | PascalCase | `:CruiseState`, `:ManeuveringState`, `:UnknownOperatingState` |
| Industry abbreviations | ALL-CAPS | `:AMM`, `:BF`, `:CPP`, `:FPP` |

### Ontology IRIs

Module ontology IRIs use **kebab-case** path segments under `https://twin-ship.eu/twinship/`:

```
https://twin-ship.eu/twinship/base
https://twin-ship.eu/twinship/vessel
https://twin-ship.eu/twinship/weather-conditions
https://twin-ship.eu/twinship/operational-modes
https://twin-ship.eu/twinship/operational-context
https://twin-ship.eu/twinship/statistics
https://twin-ship.eu/twinship/qudt-vocabulary
https://twin-ship.eu/twinship/core
```

Version IRIs append `/<semver>`, e.g., `https://twin-ship.eu/twinship/base/0.2.1`.

## Upper Ontology (TOP)

TwinShip uses **IDO (ISO 15926-14)** as the upper ontology:
- File: `external/IDO_20240503.ttl`
- URI: `http://rds.posccaesar.org/ontology/lis14/ont/core/1.0`
- Key classes: `ido:InanimatePhysicalObject`, `ido:Object`

All TwinShip physical entities inherit from `TwinShipInanimatePhysicalObject` which extends `ido:InanimatePhysicalObject`.

## External Dependencies

### VesselAI (Not Used)
- **URI**: `http://www.vesselAI-project.eu/vesselai`
- **Status**: **Not imported** by any TwinShip module, and no local copy is kept in this repository.
- **Rationale**: VesselAI is DUL-based; TwinShip uses IDO (ISO 15926-14). The upper ontologies are categorially incompatible — e.g., VesselAI `Vessel` is a `dul:Agent` while TwinShip `VesselSystem` is an `ido:InanimatePhysicalObject`. Selected TwinShip terms carry `rdfs:seeAlso` annotations pointing to related VesselAI terms for traceability.

### QUDT
- **Purpose**: Quantities, units, and dimensions
- **Files**: 
  - Schema: `external/SCHEMA_QUDT-simplified.ttl`
  - Quantity Kinds: `vocabularies/VOCAB_QUDT-QUANTITY-KINDS-simplified.ttl`
  - Units: `vocabularies/VOCAB_QUDT_UNIT2-simplified.ttl`

### PAV
- **Purpose**: Provenance metadata
- **File**: `external/PAV-simplified.ttl` (reduced subset of PAV, Apache-2.0)

## Catalog File

`catalog-v001.xml` maps ontology URIs to local files for Protégé and other tools:

```xml
<!-- TwinShip Ontologies -->
<uri name="https://twin-ship.eu/twinship/base" uri="twinship-base.ttl"/>
<uri name="https://twin-ship.eu/twinship/core" uri="twinship-core.ttl"/>
<uri name="https://twin-ship.eu/twinship/vessel" uri="modules/vessel.ttl"/>
<uri name="https://twin-ship.eu/twinship/weather-conditions" uri="modules/weather-conditions.ttl"/>

<!-- External Ontologies -->
<uri name="http://rds.posccaesar.org/ontology/lis14/ont/core/1.0" uri="external/IDO_20240503.ttl"/>
<uri name="http://qudt.org/schema/qudt/" uri="external/SCHEMA_QUDT-simplified.ttl"/>
```

This enables Protégé and other tools to resolve `owl:imports` statements to local files instead of fetching from the web.
## Adding New Modules

The `modules/` directory contains five fully implemented modules. To add a new module:

1. Create `model/modules/<name>.ttl` with `owl:imports <https://twin-ship.eu/twinship/base>` (also import any module whose classes it uses; imports must stay a DAG)
2. Add a URI mapping entry to `model/catalog-v001.xml`
3. Add `owl:imports <https://twin-ship.eu/twinship/<name>>` to `model/twinship-core.ttl`
4. Run `./scripts/generate_website.sh` to verify integration

## Version Information

- **Version**: 0.2.1
- **Created**: 2025-01-21
- **Last Updated**: 2026-12-04

## Usage Examples

### Load in Protégé
Open `model/twinship-core.ttl` - the catalog will automatically resolve all imports to local files.

### Query with SPARQL
```sparql
PREFIX : <https://twin-ship.eu/twinship#>
PREFIX ido: <http://rds.posccaesar.org/ontology/lis14/rdl/>

SELECT ?vessel ?name WHERE {
    ?vessel a :VesselSystem ;
            rdfs:label ?name .
}
```

### Generate Documentation
```bash
./scripts/generate_website.sh --verbose
```

This creates:
- `build/twinship-core-complete.ttl` — All modules merged
- `build/twinship-core-complete-docs-viz.ttl` — Documentation-friendly build
- `docs/website/documentation/index-en.html` — WIDOCO HTML documentation
- `docs/website/documentation/webvowl/` — WebVOWL interactive visualization
- `docs/website/index.html` — Landing page

## License

The TwinShip ontology files are licensed under CC BY 4.0 (see the repository `LICENSE`). Each ontology header states this with `dcterms:license <https://creativecommons.org/licenses/by/4.0/>`. Third-party files in `external/` and `vocabularies/` keep their own licences; see `REUSE.toml`. Definitions quoted from the IMO Compendium (properties with an IMO `skos:notation` code and `dcterms:source <https://www.imo.org/>`) remain © IMO and are not covered by CC BY 4.0; the affected modules state this in `dcterms:rights`.
