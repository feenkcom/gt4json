"
I am NeoJSONSchemaValidator.

Given a NeoJSONSchema and a JSON instance I run a validation and collect NeoJSONValidationErrors, if any.

With enforcesAdditionalProperties: true I also refuse the keys of an object that its schema does not allow (additionalProperties), in the instance and in all its sub instances (validatorFor:). The option is off by default: additionalProperties is then ignored.
"
Class {
	#name : #NeoJSONSchemaValidator,
	#superclass : #Object,
	#instVars : [
		'schema',
		'instance',
		'validationErrors',
		'enforcesAdditionalProperties'
	],
	#category : #'GToolkit4NeoJSON-Schema'
}

{ #category : #private }
NeoJSONSchemaValidator >> addCompositionErrorMessage: aMessage branches: aCollectionOfSchemas branchErrors: aCollection [
	^ self
		addValidationError: (NeoJSONSchemaCompositionError new
				instance: instance;
				schema: schema;
				message: aMessage;
				branches: aCollectionOfSchemas branchErrors: aCollection;
				yourself)
]

{ #category : #accessing }
NeoJSONSchemaValidator >> addValidationError: validationError [
	validationErrors add: validationError.
	^ false
]

{ #category : #accessing }
NeoJSONSchemaValidator >> addValidationErrorMessage: message [
	| validationError |
	validationError := NeoJSONSchemaValidationError new.
	validationError 
		instance: instance; 
		schema: schema;
		message: message. 
	^ self addValidationError: validationError
]

{ #category : #accessing }
NeoJSONSchemaValidator >> enforcesAdditionalProperties [
	"Whether I refuse the keys of an object that its schema does not allow (additionalProperties), also in its sub instances. Off by default: the keyword is then ignored"

	^ enforcesAdditionalProperties ifNil: [ false ]
]

{ #category : #accessing }
NeoJSONSchemaValidator >> enforcesAdditionalProperties: aBoolean [
	enforcesAdditionalProperties := aBoolean
]

{ #category : #'gt extensions' }
NeoJSONSchemaValidator >> gtViewDetailsIn: composite [
	<gtView>
	^ composite columnedTree
		title: 'Details';
		priority: 30;
		items: [ {#valid -> self isValid.
				#instance -> instance.
				#schema -> self schema.
				#validationErrors
					-> (self validationErrors withIndexCollect: [ :each :index | index -> each ])} ];
		children: [ :anObject | 
			(anObject isKindOf: Association)
				ifTrue: [ (anObject value isKindOf: OrderedCollection)
						ifTrue: [ anObject value ]
						ifFalse: [ #() ] ]
				ifFalse: [ #() ] ];
		column: 'Key' text: #key;
		column: 'Value'
			text: #value
			weight: 3;
		send: #value
]

{ #category : #'gt extensions' }
NeoJSONSchemaValidator >> gtViewValidationErrorsIn: composite [
	<gtView>
	self isValid ifTrue: [ ^ composite empty ].
	^ composite columnedList
		title: 'Validation errors';
		priority: 20;
		items: [ self validationErrors ];
		column: 'Location' text: [ :each |
			each location ifNil: [ '' ] ifNotNil: [ :location | #/ join: location ] ];
		column: 'Message' text: #message
]

{ #category : #initialization }
NeoJSONSchemaValidator >> initialize [
	super initialize.
	validationErrors := OrderedCollection new
]

{ #category : #validation }
NeoJSONSchemaValidator >> isArrayInstance [
	"A String is a SequenceableCollection, but not a JSON array"

	^ (instance isKindOf: SequenceableCollection) and: [ instance isString not ]
]

{ #category : #private }
NeoJSONSchemaValidator >> isDeclaredProperty: aKey [
	"Whether aKey is in the properties of my schema or matches one of its patternProperties"

	(schema properties
		ifNotNil: [ :properties | properties includesKey: aKey ]
		ifNil: [ false ]) ifTrue: [ ^ true ].
	^ schema patternProperties
		ifNil: [ false ]
		ifNotNil: [ :patterns | patterns keys anySatisfy: [ :aPattern | aPattern asRegex search: aKey asString ] ]
]

{ #category : #testing }
NeoJSONSchemaValidator >> isValid [
	^ validationErrors isEmpty
]

{ #category : #private }
NeoJSONSchemaValidator >> jsonStringOf: anObject [
	"Return anObject written as JSON, for validation messages that name values: their readers expect JSON, not the printString of Smalltalk objects"

	^ [ NeoJSONWriter toString: anObject ]
		on: Error
		do: [ :anError | anObject printString ]
]

{ #category : #accessing }
NeoJSONSchemaValidator >> knowTypes [
	^ #('number' 'integer' 'string' 'boolean' 'null' 'object' 'array')
]

{ #category : #accessing }
NeoJSONSchemaValidator >> knownFormats [
	^ #( 'date-time' )
]

{ #category : #accessing }
NeoJSONSchemaValidator >> schema [
	^ schema
]

{ #category : #accessing }
NeoJSONSchemaValidator >> schema: jsonSchema [
	schema := jsonSchema
]

{ #category : #validation }
NeoJSONSchemaValidator >> validate: jsonInstance [
	validationErrors removeAll.
	instance := jsonInstance.
	schema raw = true 
		ifTrue: [ ^ true ].
	schema raw = false
		ifTrue: [ ^ self addValidationErrorMessage: 'false JSON Schema is always invalid' ].
	schema isEmpty 
		ifTrue: [ ^ true ].
	self validateType.
	self validateNumeric.
	self validateString.
	self validateObject.
	self validateArray.
	self validateGeneric.
	self validateComposition.
	self validateConditionals.
	^ self isValid
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateAdditionalProperties [
	"The keys of an object instance that are neither in properties nor match patternProperties are additional: refused when additionalProperties is false, validated against it when it is a schema"

	| additionalProperties additional |
	instance isDictionary ifFalse: [ ^ self ].
	additionalProperties := schema additionalProperties.
	(additionalProperties isNil or: [ additionalProperties = true ])
		ifTrue: [ ^ self ].
	additional := instance keys reject: [ :key | self isDeclaredProperty: key ].
	additional ifEmpty: [ ^ self ].
	additionalProperties = false
		ifTrue: [ ^ self
				addValidationError: (NeoJSONSchemaAdditionalPropertiesError new
						instance: instance;
						schema: schema;
						additionalProperties: additional
							allowedProperties: (schema properties ifNil: [ #() ] ifNotNil: [ :properties | properties keys ]);
						yourself) ].
	additional
		do: [ :key | 
			| subValidator |
			subValidator := self
					validatorFor: (schema resolveSubSchema: additionalProperties).
			(subValidator validate: (instance at: key))
				ifFalse: [ subValidator validationErrors
						do: [ :error | self addValidationError: (error pushLocation: key) ] ] ]
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateArray [
	| lastPrefixItemMatch incomplete |
	lastPrefixItemMatch := 0.
	schema prefixItems
		ifNotNil: [ :prefixItems | 
			incomplete := false.
			self isArrayInstance
				ifTrue: [ prefixItems
						doWithIndex: [ :prefixItem :index | 
							| subSchema subValidator subInstance |
							subSchema := schema resolveSubSchema: prefixItem.
							subValidator := self validatorFor: subSchema.
							index > instance size
								ifTrue: [ incomplete := true ]
								ifFalse: [ subInstance := instance at: index.
									(subValidator validate: subInstance)
										ifTrue: [ lastPrefixItemMatch := index ]
										ifFalse: [ subValidator validationErrors
												do: [ :error | self addValidationError: (error pushLocation: index - 1) ] ] ] ].
					incomplete
						ifTrue: [ self addValidationErrorMessage: 'array required prefixItems missing' ] ] ].
	schema items
		ifNotNil: [ :items | 
			| itemsSchema itemsValidator |
			itemsSchema := schema resolveSubSchema: items.
			itemsValidator := self validatorFor: itemsSchema.
			self isArrayInstance
				ifTrue: [ instance
						doWithIndex: [ :item :index | 
							index > lastPrefixItemMatch
								ifTrue: [ (itemsValidator validate: item)
										ifFalse: [ itemsValidator validationErrors
												do: [ :error | self addValidationError: (error pushLocation: index - 1) ] ] ] ] ] ].
	schema uniqueItems
		ifNotNil: [ :uniqueItems | 
			uniqueItems
				ifTrue: [ ((instance isKindOf: SequenceableCollection)
						and: [ instance asSet size = instance size ])
						ifFalse: [ self addValidationErrorMessage: 'array uniqueItems expected' ] ] ].
	schema minItems
		ifNotNil: [ :minItems | 
			((instance isKindOf: SequenceableCollection) and: [ minItems <= instance size ])
				ifFalse: [ self
						addValidationErrorMessage: ('less than minItems [{1}]' format: {minItems}) ] ].
	schema maxItems
		ifNotNil: [ :maxItems | 
			((instance isKindOf: SequenceableCollection) and: [ instance size <= maxItems ])
				ifFalse: [ self
						addValidationErrorMessage: ('more than maxItems [{1}]' format: {maxItems}) ] ].
	schema contains
		ifNotNil: [ :contains | 
			| containsSchema containsValidator |
			containsSchema := schema resolveSubSchema: contains.
			containsValidator := self validatorFor: containsSchema.
			((instance isKindOf: SequenceableCollection)
				and: [ instance anySatisfy: [ :each | containsValidator validate: each ] ])
				ifFalse: [ self addValidationErrorMessage: 'contains expected' ]	"minContains"	"maxContains" ]	"unevaluatedItems"
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateComposition [
	| subSchema subValidator branchErrors matches |
	schema allOf
		ifNotNil: [ :allOf | 
			(allOf
				allSatisfy: [ :each | 
					subSchema := schema resolveSubSchema: each.
					subValidator := self validatorFor: subSchema.
					subValidator validate: instance ])
				ifFalse: [ self addValidationErrorMessage: 'allOf expected' ] ].
	schema anyOf
		ifNotNil: [ :anyOf | 
			branchErrors := OrderedCollection new.
			(anyOf
				anySatisfy: [ :each | 
					subSchema := schema resolveSubSchema: each.
					subValidator := self validatorFor: subSchema.
					(subValidator validate: instance)
						or: [ branchErrors add: subValidator validationErrors copy.
							false ] ])
				ifFalse: [ self
						addCompositionErrorMessage: 'anyOf expected'
						branches: anyOf
						branchErrors: branchErrors ] ].
	schema oneOf
		ifNotNil: [ :oneOf | 
			branchErrors := OrderedCollection new.
			matches := oneOf
					count: [ :each | 
						subSchema := schema resolveSubSchema: each.
						subValidator := self validatorFor: subSchema.
						(subValidator validate: instance)
							or: [ branchErrors add: subValidator validationErrors copy.
								false ] ].
			matches = 0
				ifTrue: [ self
						addCompositionErrorMessage: 'oneOf expected'
						branches: oneOf
						branchErrors: branchErrors ].
			matches > 1
				ifTrue: [ self
						addCompositionErrorMessage: 'oneOf expected'
						branches: #()
						branchErrors: #() ] ].
	schema not
		ifNotNil: [ :not | 
			subSchema := schema resolveSubSchema: not.
			subValidator := self validatorFor: subSchema.
			(subValidator validate: instance)
				ifTrue: [ self addValidationErrorMessage: 'not expected' ] ]
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateConditionals [
	| conditionValue subSchema subValidator |
	instance isDictionary ifFalse: [ ^ self ].
	schema dependentRequired
		ifNotNil: [ :dependentRequired | 
			dependentRequired
				keysAndValuesDo: [ :key :value | 
					(instance includesKey: key)
						ifTrue: [ value \ instance keys
								ifNotEmpty: [ :missing | 
									self
										addValidationErrorMessage: ('required properties missing [{1}]' format: {', ' join: missing}) ] ] ] ].
	schema dependentSchemas
		ifNotNil: [ :dependentSchemas | 
			dependentSchemas
				keysAndValuesDo: [ :key :value | 
					(instance includesKey: key)
						ifTrue: [ subSchema := schema resolveSubSchema: value.
							subValidator := self validatorFor: subSchema.
							(subValidator validate: instance)
								ifFalse: [ subValidator validationErrors do: [ :error | self addValidationError: error ] ] ] ] ].
	conditionValue := nil.
	schema if
		ifNotNil: [ :if | 
			subSchema := schema resolveSubSchema: if.
			conditionValue := (self validatorFor: subSchema) validate: instance ].
	schema then
		ifNotNil: [ :then | 
			conditionValue = true
				ifTrue: [ subSchema := schema resolveSubSchema: then.
					((self validatorFor: subSchema) validate: instance)
						ifFalse: [ self addValidationErrorMessage: 'if/then failed' ] ] ].
	schema else
		ifNotNil: [ :else | 
			conditionValue = false
				ifTrue: [ subSchema := schema resolveSubSchema: else.
					((self validatorFor: subSchema) validate: instance)
						ifFalse: [ self addValidationErrorMessage: 'if/else failed' ] ] ]
]

{ #category : #formats }
NeoJSONSchemaValidator >> validateFormatDateTime [
	[ DateAndTime fromString: instance ]
		on: Error 
		do: [ self addValidationError: 'string format date-time expected' ] 
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateGeneric [
	schema const
		ifNotNil: [ :const | 
			instance = const
				ifFalse: [ self
						addValidationErrorMessage: ('{1} not equal to const {2}'
								format: {self jsonStringOf: instance.
										self jsonStringOf: const}) ] ].
	schema enum
		ifNotNil: [ :enum | 
			(enum includes: instance)
				ifFalse: [ self
						addValidationErrorMessage: ('{1} not part of enum {2}'
								format: {self jsonStringOf: instance.
										self jsonStringOf: enum asArray}) ] ]
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateNumeric [
	schema multipleOf ifNotNil: [ :multiple |
		(instance isNumber and: [ (instance // multiple) * multiple = instance ])
			ifFalse: [ self addValidationErrorMessage: ('not multipleOf [{1}]' format: { multiple }) ] ].
	schema minimum ifNotNil: [ :minimum |
		(instance isNumber and: [ minimum <= instance ])
			ifFalse: [ self addValidationErrorMessage: ('smaller than minimum [{1}]' format: { minimum }) ] ].
	schema exclusiveMinimum ifNotNil: [ :minimum |
		(instance isNumber and: [ minimum < instance ])
			ifFalse: [ self addValidationErrorMessage: ('smaller or equal than exclusiveMinimum [{1}]' format: { minimum }) ] ].
	schema maximum ifNotNil: [ :maximum |
		(instance isNumber and: [ instance <= maximum ])
			ifFalse: [ self addValidationErrorMessage: ('larger than maximum [{1}]' format: { maximum }) ] ].
	schema exclusiveMaximum ifNotNil: [ :maximum |
		(instance isNumber and: [ instance < maximum ])
			ifFalse: [ self addValidationErrorMessage: ('larger or equal than maximum [{1}]' format: { maximum }) ] ].
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateObject [
	schema properties
		ifNotNil: [ :properties | 
			properties
				keysAndValuesDo: [ :key :value | 
					| subSchema subValidator subInstance |
					subSchema := schema resolveSubSchema: value.
					subValidator := self validatorFor: subSchema.
					(instance isDictionary and: [ instance includesKey: key ])
						ifTrue: [ subInstance := instance at: key.
							(subValidator validate: subInstance)
								ifFalse: [ subValidator validationErrors
										do: [ :error | self addValidationError: (error pushLocation: key) ] ] ] ] ].
	schema required
		ifNotNil: [ :required | 
			instance isDictionary
				ifTrue: [ required \ instance keys
						ifNotEmpty: [ :missing | 
							self
								addValidationErrorMessage: ('required properties missing [{1}]' format: {', ' join: missing}) ] ]
				ifFalse: [ self
						addValidationErrorMessage: ('required properties missing [{1}]' format: {', ' join: required}) ] ].
	schema propertyNames
		ifNotNil: [ :propertyNames | 
			instance isDictionary
				ifTrue: [ | subSchema subValidator |
					subSchema := schema resolveSubSchema: propertyNames.
					subValidator := self validatorFor: subSchema.
					instance keys
						do: [ :key | 
							(subValidator validate: key)
								ifFalse: [ subValidator validationErrors
										do: [ :error | self addValidationError: (error pushLocation: key) ] ] ] ] ].
	schema minProperties
		ifNotNil: [ :minProperties | 
			(instance isDictionary and: [ minProperties <= instance keys size ])
				ifFalse: [ self
						addValidationErrorMessage: ('object minProperties [{1}] expected' format: {minProperties}) ] ].
	schema maxProperties
		ifNotNil: [ :maxProperties | 
			(instance isDictionary and: [ instance keys size <= maxProperties ])
				ifFalse: [ self
						addValidationErrorMessage: ('object maxProperties [{1}] expected' format: {maxProperties}) ] ].
	self enforcesAdditionalProperties ifTrue: [ self validateAdditionalProperties ]	"patternProperties: only its keys are used, by validateAdditionalProperties; its values are not validated"	"unevaluatedProperties"
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateString [
	schema minLength ifNotNil: [ :minimum |
		(instance isString and: [ minimum <= instance size ])
			ifFalse: [ self addValidationErrorMessage: ('string minLength [{1}] expected' format: { minimum }) ] ].
	schema maxLength ifNotNil: [ :maximum |
		(instance isString and: [ instance size <= maximum ])
			ifFalse: [ self addValidationErrorMessage: ('string maxLength [{1}] expected' format: { maximum }) ] ].
	schema pattern ifNotNil: [ :pattern |
		(instance isString and: [ instance matchesRegex: pattern ])
			ifFalse: [ self addValidationErrorMessage: ('string does not match pattern [{1}]' format: { pattern }) ] ].
	schema format ifNotNil: [ :format |
		(self knownFormats includes: format)
			ifTrue: [ self perform: #validateFormat , (($- split: format) flatCollect: #capitalized as: String) ] ].
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateType [
	schema type ifNotNil: [ :type |
		type isArray
			ifTrue: [
				(type anySatisfy: [ :each |
						(self knowTypes includes: each)
							and: [ self perform: (#validateType , each capitalized) asSymbol ] ])
					ifFalse: [ self addValidationErrorMessage: ('{1] expected' format: { ' or' join: type }) ] ]
			ifFalse: [
				(self knowTypes includes: type)
					ifTrue: [ 
						(self perform: (#validateType , type capitalized) asSymbol)
							ifFalse: [ self addValidationErrorMessage: ('{1} expected' format: { type }) ] ] ] ]
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeArray [
	^ self isArrayInstance
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeBoolean [
	^ instance isBoolean
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeInteger [
	^ instance isNumber 
		and: [ instance isInteger  
					or: [ instance asInteger = instance ] ]
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeNull [
	^ instance isNil
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeNumber [
	^ instance isNumber
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeObject [
	^ instance isDictionary
]

{ #category : #validation }
NeoJSONSchemaValidator >> validateTypeString [
	^ instance isString
]

{ #category : #accessing }
NeoJSONSchemaValidator >> validationErrors [
	^ validationErrors
]

{ #category : #private }
NeoJSONSchemaValidator >> validatorFor: aSubSchema [
	"A validator of aSubSchema with my options"

	^ aSubSchema validator
		enforcesAdditionalProperties: self enforcesAdditionalProperties;
		yourself
]
