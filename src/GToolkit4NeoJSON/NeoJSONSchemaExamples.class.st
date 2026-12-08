Class {
	#name : #NeoJSONSchemaExamples,
	#superclass : #Object,
	#category : #'GToolkit4NeoJSON-Schema'
}

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> accessorsOnBothKinds [
	"The same schema read from JSON, built with String keys and built with Symbol keys"

	<gtExample>
	<return: #NeoJSONSchema>
	| parsed fromStrings fromSymbols |
	parsed := NeoJSONSchema new json: (NeoJSONObject fromString: '{"type":"string","description":"d","$comment":"c","minLength":2}').
	fromStrings := NeoJSONSchema new json: (NeoJSONObject new at: 'type' put: 'string'; at: 'description' put: 'd'; at: '$comment' put: 'c'; at: 'minLength' put: 2; yourself).
	fromSymbols := NeoJSONSchema new json: (NeoJSONObject new at: #type put: 'string'; at: #description put: 'd'; at: #'$comment' put: 'c'; at: #minLength put: 2; yourself).
	{ parsed. fromStrings. fromSymbols } do: [ :each |
		self assert: each type = 'string'.
		self assert: each description = 'd'.
		self assert: each comment = 'c'.
		self assert: each minLength = 2.
		self assert: each maxLength isNil.
		self assert: (each validate: 'abc').
		self assert: (each validate: 'a') not ].
	self assert: fromSymbols = parsed.
	^ parsed
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> additionalPropertiesAreIgnoredByDefault [
	"A validator does not check additionalProperties unless it enforces them"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| validator |
	validator := self schemaWithoutAdditionalProperties validator.
	self assert: validator enforcesAdditionalProperties not.
	self
		assert: (validator
				validate: (STONJSON fromString: '{"filter":{"operator":"and","x":1},"top":1}')).
	^ validator
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> additionalPropertiesAreRefusedWhenEnforced [
	"An enforcing validator refuses the keys that the properties do not have, at every level, with one error per object that names them; its sub-validators enforce too"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| validator rootError |
	validator := self schemaWithoutAdditionalProperties validator
			enforcesAdditionalProperties: true;
			yourself.
	self
		assert: (validator
				validate: (STONJSON
						fromString: '{"filter":{"operator":"and","x":1},"items":[{"name":"a"},{"name":"b","z":2,"y":3}],"top":1}'))
				not.
	self
		assert: (validator validationErrors collect: [ :each | each messageText ]) asArray
				sorted
		equals: #('@[filter] additional properties not allowed [x]' '@[items/1] additional properties not allowed [y, z]' 'additional properties not allowed [top]').
	rootError := validator validationErrors detect: [ :each | each location isNil ].
	self assert: rootError class equals: NeoJSONSchemaAdditionalPropertiesError.
	self assert: rootError additionalProperties equals: #('top').
	self assert: rootError allowedProperties equals: #('filter' 'items').
	self
		assert: (validator
				validate: (STONJSON fromString: '{"filter":{"operator":"and"},"items":[{"name":"a"}]}')).
	^ validator
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> additionalPropertiesSchemaAndPatternProperties [
	"A schema as additionalProperties validates the values of the other keys; a key that matches patternProperties is not additional"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| validator |
	validator := (NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"type":"object","properties":{"a":{}},"patternProperties":{"^x-":{}},"additionalProperties":{"type":"integer"}}'))
			validator.
	validator enforcesAdditionalProperties: true.
	self
		assert: (validator validate: (STONJSON fromString: '{"a":"s","x-b":"t","c":1,"d":"u"}'))
				not.
	self
		assert: (validator validationErrors collect: [ :each | each messageText ]) asArray
		equals: #('@[d] integer expected').
	^ validator
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> anyOfKeepsTheErrorsOfTheFittingBranch [
	"A failing anyOf keeps the errors of its branches, located from the root. The branch whose errors are all inside the instance is the one it fits: here the wrapper key a is right and its value is wrong"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| validator error |
	validator := (NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"type":"object","properties":{"items":{"type":"array","items":{"anyOf":[{"type":"object","properties":{"a":{"type":"object","properties":{"n":{"type":"string"}},"additionalProperties":false}},"required":["a"],"additionalProperties":false},{"type":"object","properties":{"b":{}},"required":["b"],"additionalProperties":false}]}}}}'))
			validator.
	validator enforcesAdditionalProperties: true.
	self
		assert: (validator validate: (STONJSON fromString: '{"items":[{"a":{"n":"x","m":1}}]}'))
				not.
	error := validator validationErrors first.
	self assert: error messageText equals: '@[items/0] anyOf expected'.
	self assert: error branchErrors size equals: 2.
	self
		assert: (error fittingBranchErrors collect: [ :each | each messageText ]) asArray
		equals: #('@[items/0/a] additional properties not allowed [m]').
	self
		assert: (validator validate: (STONJSON fromString: '{"items":[{"c":1}]}')) not.
	self assert: validator validationErrors first fittingBranchErrors isEmpty.
	^ validator
]

{ #category : #'examples - array locations' }
NeoJSONSchemaExamples >> arrayItemErrorsAreLocatedFromZero [
	"Array locations count from 0, as JSON Pointer (RFC 6901) does: the second entry is at methods/1"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema validator |
	schema := NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"type":"object","properties":{"methods":{"type":"array","items":{"type":"string"}}}}').
	validator := schema validator.
	self
		assert: (validator validate: (STONJSON fromString: '{"methods":["a",2,"c",4]}')) not.
	self
		assert: (validator validationErrors collect: [ :each | each location asArray ]) asArray
		equals: #(#('methods' 1) #('methods' 3)).
	self
		assert: validator validationErrors first messageText
		equals: '@[methods/1] string expected'.
	^ validator
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> dependentRequiredValidatesStringKeyedData [
	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new json: (NeoJSONObject fromString: '{"type":"object","dependentRequired":{"a":["b"]}}').
	self assert: (schema validate: (STONJSON fromString: '{"a":1}')) not.
	self assert: (schema validate: (STONJSON fromString: '{"a":1,"b":2}')).
	self assert: (schema validate: (STONJSON fromString: '{"c":1}')).
	^ schema
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> enforcedAdditionalPropertiesInAnyOf [
	"The branches of an anyOf enforce too: an object with the keys of two branches matches neither"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema validator instance |
	schema := NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"anyOf":[{"type":"object","properties":{"a":{}},"required":["a"],"additionalProperties":false},{"type":"object","properties":{"b":{}},"required":["b"],"additionalProperties":false}]}').
	instance := STONJSON fromString: '{"a":1,"b":2}'.
	self assert: (schema validator validate: instance).
	validator := schema validator
			enforcesAdditionalProperties: true;
			yourself.
	self assert: (validator validate: (STONJSON fromString: '{"a":1}')).
	self assert: (validator validate: instance) not.
	self
		assert: (validator validationErrors collect: [ :each | each messageText ]) asArray
		equals: #('anyOf expected').
	^ validator
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> equalityAndJsonOutput [
	<gtExample>
	<return: #NeoJSONSchema>
	| parsed schema |
	parsed := NeoJSONObject fromString: self stringAndSymbolKeysSchemaJson.
	schema := NeoJSONSchema new json: parsed.
	self assert: schema = (NeoJSONSchema new json: (NeoJSONObject fromString: self stringAndSymbolKeysSchemaJson)).
	self assert: schema json = parsed.
	self assert: parsed = schema json.
	self assert: (NeoJSONWriter toString: schema json) = (NeoJSONWriter toString: parsed).
	self assert: (NeoJSONWriter toStringPretty: schema json) = (NeoJSONWriter toStringPretty: parsed).
	^ schema
]

{ #category : #accessing }
NeoJSONSchemaExamples >> firstSchema [
	<gtExample>
	<return: #NeoJSONSchema>
	| jsonObject schema |
	jsonObject := NeoJSONObject fromString: self firstSchemaJson.
	schema := NeoJSONSchema new json: jsonObject.
	^ schema
]

{ #category : #accessing }
NeoJSONSchemaExamples >> firstSchemaInstanceOneJson [
	^ '{
  "productId": 1,
  "productName": "An ice sculpture",
  "price": 12.50,
  "tags": [ "cold", "ice" ],
  "dimensions": {
    "length": 7.0,
    "width": 12.0,
    "height": 9.5
  },
  "warehouseLocation": {
    "latitude": -78.75,
    "longitude": 20.4
  }
}'
]

{ #category : #accessing }
NeoJSONSchemaExamples >> firstSchemaInstanceTwoJson [
	^ '{
  "productId": 1,
  "productName": "An ice sculpture",
  "price": 12.50,
  "tags": [ "cold", "ice" ],
  "dimensions": {
    "length": 7.0,
    "width": 12.0
  },
  "warehouseLocation": {
    "latitude": -200.4
  }
}'
]

{ #category : #accessing }
NeoJSONSchemaExamples >> firstSchemaJson [
	^ '{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://example.com/product.schema.json",
  "title": "Product",
  "description": "A product from Acme''s catalog",
  "type": "object",
  "$defs": {
    "Coordinates": {
      "title": "Longitude and Latitude",
      "description": "A geographical coordinate on a planet (most commonly Earth).",
      "required": [ "latitude", "longitude" ],
      "type": "object",
      "properties": {
        "latitude": {
          "type": "number",
          "minimum": -90,
          "maximum": 90
        },
        "longitude": {
          "type": "number",
          "minimum": -180,
          "maximum": 180
        }
      }
    }
  },
  "properties": {
    "productId": {
      "description": "The unique identifier for a product",
      "type": "integer"
    },
    "productName": {
      "description": "Name of the product",
      "type": "string"
    },
    "price": {
      "description": "The price of the product",
      "type": "number",
      "exclusiveMinimum": 0
    },
    "tags": {
      "description": "Tags for the product",
      "type": "array",
      "items": {
        "type": "string"
      },
      "minItems": 1,
      "uniqueItems": true
    },
    "dimensions": {
      "type": "object",
      "properties": {
        "length": {
          "type": "number"
        },
        "width": {
          "type": "number"
        },
        "height": {
          "type": "number"
        }
      },
      "required": [ "length", "width", "height" ]
    },
    "warehouseLocation": {
      "description": "Coordinates of the warehouse where the product is located.",
      "$ref": "#/$defs/Coordinates"
    }
  },
  "required": [ "productId", "productName", "price" ]
}'
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> oneOfErrorsKeepTheBranchesOnlyWhenNoneMatched [
	"A oneOf that no branch matched keeps its branches and their errors; one that several matched has none to report"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| validator error |
	validator := (NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"oneOf":[{"type":"object","properties":{"a":{"type":"string"}},"required":["a"]},{"type":"object","properties":{"b":{}},"required":["b"]}]}'))
			validator.
	self assert: (validator validate: (STONJSON fromString: '{"a":1}')) not.
	error := validator validationErrors first.
	self assert: error branchErrors size equals: 2.
	self assert: error alternativeKeys equals: #('a' 'b').
	self
		assert: (error fittingBranchErrors collect: [ :each | each messageText ]) asArray
		equals: #('@[a] string expected').
	self assert: (validator validate: (STONJSON fromString: '{"a":"x","b":1}')) not.
	error := validator validationErrors first.
	self assert: error messageText equals: 'oneOf expected'.
	self assert: error branchErrors isEmpty.
	self assert: error alternativeKeys isEmpty.
	^ validator
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> parsedSchemaValidatesStringKeyedData [
	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new json: (NeoJSONObject fromString: self stringAndSymbolKeysSchemaJson).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":1}')).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":"old"}')) not.
	self assert: (schema validate: (STONJSON fromString: '{"age":1}')) not.
	^ schema
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> parsedSchemaValidatesSymbolKeyedData [
	"Data built with Symbol keys in a NeoJSONObject"

	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new json: (NeoJSONObject fromString: self stringAndSymbolKeysSchemaJson).
	self assert: (schema validate: (NeoJSONObject new at: #name put: 'x'; at: #age put: 1; yourself)).
	self assert: (schema validate: (NeoJSONObject new at: #name put: 'x'; at: #age put: 'old'; yourself)) not.
	self assert: (schema validate: (NeoJSONObject new at: #age put: 1; yourself)) not.
	^ schema
]

{ #category : #'examples - array locations' }
NeoJSONSchemaExamples >> prefixItemErrorsAreLocatedFromZero [
	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema validator |
	schema := NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"type":"array","prefixItems":[{"type":"string"},{"type":"integer"}]}').
	validator := schema validator.
	self assert: (validator validate: (STONJSON fromString: '["a","b"]')) not.
	self
		assert: (validator validationErrors collect: [ :each | each location asArray ]) asArray
		equals: #(#(1)).
	self assert: (validator validate: (STONJSON fromString: '["a",2]')).
	^ validator
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> refToDefsInParsedSchema [
	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new
			json: (NeoJSONObject fromString: '{"$defs":{"positive":{"type":"integer","minimum":1}},"type":"object","properties":{"n":{"$ref":"#/$defs/positive"}}}').
	self assert: (schema validate: (STONJSON fromString: '{"n":3}')).
	self assert: (schema validate: (STONJSON fromString: '{"n":0}')) not.
	self assert: (schema validate: (STONJSON fromString: '{"n":"x"}')) not.
	^ schema
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> refToDefsInStringKeyedSchema [
	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new
			json: (NeoJSONObject new
					at: '$defs' put: (NeoJSONObject new at: 'positive' put: (NeoJSONObject new at: 'type' put: 'integer'; at: 'minimum' put: 1; yourself); yourself);
					at: 'type' put: 'object';
					at: 'properties' put: (NeoJSONObject new at: 'n' put: (NeoJSONObject new at: '$ref' put: '#/$defs/positive'; yourself); yourself);
					yourself).
	self assert: (schema validate: (STONJSON fromString: '{"n":3}')).
	self assert: (schema validate: (STONJSON fromString: '{"n":0}')) not.
	^ schema
]

{ #category : #'examples - additional properties' }
NeoJSONSchemaExamples >> schemaWithoutAdditionalProperties [
	"An object, its nested object and the objects of its array allow only their properties"

	<gtExample>
	<return: #NeoJSONSchema>
	^ NeoJSONSchema new
		json: (NeoJSONObject
				fromString: '{"type":"object","additionalProperties":false,"properties":{"filter":{"type":"object","additionalProperties":false,"properties":{"operator":{"type":"string"}}},"items":{"type":"array","items":{"type":"object","additionalProperties":false,"properties":{"name":{"type":"string"}}}}}}')
]

{ #category : #accessing }
NeoJSONSchemaExamples >> stringAndSymbolKeysSchemaJson [
	^ '{"type":"object","properties":{"name":{"type":"string"},"age":{"type":"integer"}},"required":["name"]}'
]

{ #category : #'examples - array locations' }
NeoJSONSchemaExamples >> stringIsNotAnArray [
	"A String is a SequenceableCollection in Smalltalk, but not a JSON array: the error is the type, not one error per character"

	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema validator |
	schema := NeoJSONSchema new
			json: (NeoJSONObject
					fromString: '{"type":"object","properties":{"methods":{"type":"array","items":{"type":"string"}}}}').
	validator := schema validator.
	self
		assert: (validator validate: (STONJSON fromString: '{"methods":"Foo>>#bar"}')) not.
	self assert: validator validationErrors size equals: 1.
	self
		assert: validator validationErrors first messageText
		equals: '@[methods] array expected'.
	self
		assert: (validator validate: (STONJSON fromString: '{"methods":["Foo>>#bar"]}')).
	^ validator
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> stringKeyedSchemaValidatesStringKeyedData [
	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new
			json: (NeoJSONObject new
					at: 'type' put: 'object';
					at: 'properties'
						put: (NeoJSONObject new
								at: 'name' put: (NeoJSONObject new at: 'type' put: 'string'; yourself);
								at: 'age' put: (NeoJSONObject new at: 'type' put: 'integer'; yourself);
								yourself);
					at: 'required' put: #('name');
					yourself).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":1}')).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":"old"}')) not.
	self assert: (schema validate: (STONJSON fromString: '{"age":1}')) not.
	self assert: schema type = 'object'.
	^ schema
]

{ #category : #'examples - string and symbol keys' }
NeoJSONSchemaExamples >> symbolKeyedSchemaValidatesStringKeyedData [
	"A schema built with Symbol keys, as #putObjectSchemaAt:properties: and #putStringSchemaAt: build it"

	<gtExample>
	<return: #NeoJSONSchema>
	| schema |
	schema := NeoJSONSchema new
			json: (NeoJSONObject new
					at: #type put: 'object';
					at: #properties
						put: (NeoJSONObject new
								putStringSchemaAt: #name;
								at: #age put: (NeoJSONObject new at: #type put: 'integer'; yourself);
								yourself);
					at: #required put: #('name');
					yourself).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":1}')).
	self assert: (schema validate: (STONJSON fromString: '{"name":"x","age":"old"}')) not.
	self assert: (schema validate: (STONJSON fromString: '{"age":1}')) not.
	self assert: (schema json at: 'properties') keys asArray equals: #('name' 'age').
	^ schema
]

{ #category : #accessing }
NeoJSONSchemaExamples >> validateFirstSchemaInstanceOne [
	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema instance validator |
	schema := self firstSchema.
	instance := NeoJSONObject fromString: self firstSchemaInstanceOneJson.
	validator := schema validator.
	self assert: (validator validate: instance).
	self assert: validator validationErrors isEmpty.
	^ validator
]

{ #category : #accessing }
NeoJSONSchemaExamples >> validateFirstSchemaInstanceTwo [
	<gtExample>
	<return: #NeoJSONSchemaValidator>
	| schema instance validator |
	schema := self firstSchema.
	instance := NeoJSONObject fromString: self firstSchemaInstanceTwoJson.
	validator := schema validator.
	self assert: (validator validate: instance) not.
	self assert: validator validationErrors notEmpty.
	^ validator
]
