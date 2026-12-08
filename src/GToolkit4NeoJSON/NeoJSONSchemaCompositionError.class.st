"
I am NeoJSONSchemaCompositionError.

I register an anyOf that no branch matched, or a oneOf that no branch or several branches matched. When no branch matched I keep the branch schemas (branches) and the errors of each branch (branchErrors), located from the root as I am. The branch that the instance fits is the only one whose errors are all inside the instance (in a property or an item) or are unknown keys of the instance itself (fittingBranchErrors), such as a wrong value inside the one key that the branch requires, or an extra key next to it. alternativeKeys describes each branch by its property names.
"
Class {
	#name : #NeoJSONSchemaCompositionError,
	#superclass : #NeoJSONSchemaValidationError,
	#instVars : [
		'branches',
		'branchErrors',
		'fittingErrors'
	],
	#category : #'GToolkit4NeoJSON-Schema'
}

{ #category : #accessing }
NeoJSONSchemaCompositionError >> alternativeKeys [
	"The property names of each branch, joined, when no branch matched and every branch is an object with properties, or empty"

	| alternatives |
	self branchErrors ifEmpty: [ ^ #() ].
	alternatives := (branches ifNil: [ #() ])
			collect: [ :each | 
				((schema resolveSubSchema: each) properties ifNil: [ ^ #() ]) keys
					ifEmpty: [ ^ #() ]
					ifNotEmpty: [ :aCollection | ', ' join: (aCollection collect: [ :aKey | aKey asString ]) asArray sort ] ].
	^ alternatives asOrderedCollection
		removeDuplicates;
		asArray
]

{ #category : #accessing }
NeoJSONSchemaCompositionError >> branchErrors [
	^ branchErrors ifNil: [ #() ]
]

{ #category : #accessing }
NeoJSONSchemaCompositionError >> branches: aCollectionOfSchemas branchErrors: aCollection [
	"aCollection has the validation errors of each branch of aCollectionOfSchemas, in their order"

	| fitting |
	branches := aCollectionOfSchemas asArray.
	branchErrors := (aCollection collect: [ :each | each asArray ]) asArray.
	fitting := branchErrors
			select: [ :errors | 
				errors notEmpty
					and: [ errors
							allSatisfy: [ :each | each location notNil or: [ each isAdditionalPropertiesError ] ] ] ].
	fittingErrors := fitting size = 1 ifTrue: [ fitting first ] ifFalse: [ #() ]
]

{ #category : #accessing }
NeoJSONSchemaCompositionError >> fittingBranchErrors [
	"The errors of the only branch whose errors are all inside the instance or unknown keys of the instance, or empty when no branch or several fit"

	^ fittingErrors ifNil: [ #() ]
]

{ #category : #accessing }
NeoJSONSchemaCompositionError >> pushLocation: element [
	super pushLocation: element.
	self branchErrors
		do: [ :errors | errors do: [ :each | each pushLocation: element ] ]
]
