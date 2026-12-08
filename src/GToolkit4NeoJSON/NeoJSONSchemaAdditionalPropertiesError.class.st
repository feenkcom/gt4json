"
I am NeoJSONSchemaAdditionalPropertiesError.

I register keys of a JSON object that its schema does not allow (additionalProperties false): the additional properties, sorted, and the allowed properties, those of the schema's properties, sorted.

A NeoJSONSchemaValidator reports me only when it enforces additionalProperties.
"
Class {
	#name : #NeoJSONSchemaAdditionalPropertiesError,
	#superclass : #NeoJSONSchemaValidationError,
	#instVars : [
		'additionalProperties',
		'allowedProperties'
	],
	#category : #'GToolkit4NeoJSON-Schema'
}

{ #category : #accessing }
NeoJSONSchemaAdditionalPropertiesError >> additionalProperties [
	"The keys that the schema does not allow, sorted"

	^ additionalProperties
]

{ #category : #accessing }
NeoJSONSchemaAdditionalPropertiesError >> additionalProperties: aCollection allowedProperties: anotherCollection [
	additionalProperties := (aCollection collect: [ :each | each asString ])
			asArray sort.
	allowedProperties := (anotherCollection collect: [ :each | each asString ])
			asArray sort.
	self
		message: ('additional properties not allowed [{1}]'
				format: {', ' join: additionalProperties})
]

{ #category : #accessing }
NeoJSONSchemaAdditionalPropertiesError >> allowedProperties [
	"The keys of the properties of the schema, sorted"

	^ allowedProperties
]

{ #category : #testing }
NeoJSONSchemaAdditionalPropertiesError >> isAdditionalPropertiesError [
	^ true
]
