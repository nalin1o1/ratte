{-# OPTIONS_GHC -Wno-missing-signatures #-}
module Parser.Generic where

import Text.Parsec

import Ast
import Text.Parsec.Token
import Text.Parsec.Language
import Data.List
import Control.Exception ( assert )
import Data.Functor
import Dialect.Builtin

parseMlirOp :: String -> Either ParseError Operation
parseMlirOp = parse pOperation ""

parseMlirBlock :: String -> Either ParseError Block
parseMlirBlock = parse pBlock ""

parseMlirRegion :: String -> Either ParseError Region
parseMlirRegion = parse pRegion ""

_iMillion :: Integer
_iMillion = 1000000

mapVectorisedId :: Integer -> Integer -> Integer
mapVectorisedId v i = fromInteger $ -( _iMillion * (v + 1)) + i

tp = makeTokenParser javaStyle

-- general defns
{-
bare-id ::= (letter|[_]) (letter|digit|[_$.])*
bare-id-list ::= bare-id (`,` bare-id)*
value-id ::= `%` suffix-id
alias-name :: = bare-id
suffix-id ::= (digit+ | ((letter|id-punct) (letter|id-punct|digit)*))
-}
bareId :: Monad m => ParsecT String u m String
bareId = ((:) <$> (letter <|> char '_') <*> many (alphaNum <|> oneOf "_$.")) <* spaces
bareIdList = commaSep tp bareId <* spaces
idPunct = oneOf "$._-"
valueIdName = char '%' *> natural tp
vectorisedIdx = mapVectorisedId <$> (valueIdName <* char '#') <*> natural tp
valueId = (MkId . fromInteger <$> (try vectorisedIdx <|> valueIdName)) <* spaces
valueIds = parens tp (commaSep tp valueId) <* spaces
suffixId = many1 digit <|> ((:) <$> (letter <|> idPunct) <*> many (letter <|> idPunct <|> digit))

-- operations
{-
generic-operation     ::= string-literal `(` value-use-list? `)`  successor-list?
                          dictionary-properties? region-list? dictionary-attribute?
                          `:` function-type
custom-operation      ::= bare-id custom-operation-format
op-result-list        ::= op-result (`,` op-result)* `=`
op-result             ::= value-id (`:` integer-literal)?
successor-list        ::= `[` successor (`,` successor)* `]`
successor             ::= caret-id (`:` block-arg-list)?
dictionary-properties ::= `<` dictionary-attribute `>`
region-list           ::= `(` region (`,` region)* `)`
dictionary-attribute  ::= `{` (attribute-entry (`,` attribute-entry)*)? `}`
trailing-location     ::= `loc` `(` location `)`
-}
pOperation = spaces *> (do
    ress <- resultIds
    opName <- operationName
    opArgIds <- operationArgs
    opSuccessors <- operationSuccessors
    opPropAttrs <- operationPropAttrs
    opRegions <- operationRegions
    opAttrs <- operationAttrs
    opType <- operationType
    let outputTypes = to opType
        opRess = assert (length outputTypes == length ress) zipWith MkVal outputTypes ress
        opArgs = zipWith MkVal (from opType) opArgIds
    return $ MkOp opRess opName opArgs opSuccessors opRegions (opPropAttrs ++ opAttrs) opType) <* whiteSpace tp

resultIds = option [] $ (
        try vectorisedIds
    <|> try (commaSep tp valueId)
    <|> (singleton <$> valueId)) <* spaces
    <* char '=' <* spaces
vectorisedIds = do
    v <- valueIdName <* colon tp
    nv <- integer tp
    return [MkId . fromInteger $ mapVectorisedId v x | x <- [0..nv-1]]

operationName = stringLiteral tp <* spaces
operationArgs = valueIds
operationSuccessors = option [] (brackets tp (commaSep tp successor)) <* spaces
operationPropAttrs = option [] $ dictionaryPropAttr <* spaces
operationAttrs = option [] $ dictionaryAttr <* spaces
operationRegions = option [] (parens tp (commaSep1 tp pRegion)) <* spaces
operationType = colon tp *> (uncurry MkOpT <$> functionTypeTuple)

-- attributes
arrayAttr p = ArrayAttr <$> brackets tp (commaSep tp p)

boolLiteral = (string "true" $> 1) <|> (string "false" $> 0)
integerAttrValue =
        (flip IntegerAttr <$> (integer tp <* spaces <* colon tp) <*> mlirType)
    <|> (IntegerAttr I1 <$> boolLiteral)
stringAttrValue = StringAttr <$> stringLiteral tp
funcTypeAttrValue = TypeAttr <$> functionType
-- symbol-ref-id ::= `@` (suffix-id | string-literal) (`::` symbol-ref-id)?
flatSymbolRefAttrValue = FlatSymbolRefAttr <$> (char '@' *> (suffixId <|> stringLiteral tp))
intArrayAttrValue = arrayI
    <$> (string "array<i" *> (fromInteger <$> integer tp) <* colon tp)
    <*> commaSep tp (fromInteger <$> integer tp) <* char '>'
denseAttrValue = string "dense" *> (do
        arrVal <- angles tp numArr
        _ <- colon tp
        ty <- mlirType
        return $ DenseAttr ty arrVal)
    where
        ints = integer tp
        floats = float tp
        numArr =
                try (Int1D . return <$> ints) -- 0d case, but treated as 1d
            <|> try (Float1D . return <$> floats)
            <|> try (Int5D <$> tensor5d ints)
            <|> try (Float5D <$> tensor5d floats)
            <|> try (Int4D <$> tensor4d ints)
            <|> try (Float4D <$> tensor4d floats)
            <|> try (Int3D <$> tensor3d ints)
            <|> try (Float3D <$> tensor3d floats)
            <|> try (Int2D <$> tensor2d ints)
            <|> try (Float2D <$> tensor2d floats)
            <|> try (Int1D <$> tensor1d ints)
            <|> try (Float1D <$> tensor1d floats)
            <?> "unsupported dense array (only support up to 5 dimensions now)"
        tensor1d p = brackets tp (commaSep tp p)
        tensor2d p = brackets tp (commaSep tp (tensor1d p))
        tensor3d p = brackets tp (commaSep tp (tensor2d p))
        tensor4d p = brackets tp (commaSep tp (tensor3d p))
        tensor5d p = brackets tp (commaSep tp (tensor4d p))
{-
%0 = "arith.constant"() <{value = dense<[[[10, 20]]]> : tensor<1x1x2xi64>}> : () -> tensor<1x1x2xi64>
%1 = "arith.constant"() <{value = dense<-1> : tensor<1xi64>}> : () -> tensor<1xi64>
%2 = "arith.constant"() <{value = dense<[[[0], [-2]], [[-1], [0]]]> : tensor<2x2x1xi64>}> : () -> tensor<2x2x1xi64>
-}
linalgIteratorTypeAttrValue = StringAttr
    <$> (string "#linalg.iterator_type<" *> many1 letter <* char '>')
affineMapAttrValue = AffineMapAttr
    <$> (string "affine_map<"
        *> (MkAffineMap
            <$> (parens tp (commaSep tp affineVar) <* whiteSpace tp <* string "->" <* whiteSpace tp)
            <*>  parens tp (commaSep tp affineVar))
        <* char '>') <* whiteSpace tp
affineVar = MkAffineVar . fromInteger <$> (letter *> integer tp)
attrValue attrNm = case attrNm of
    "predicate" -> integerAttrValue
    "value" -> integerAttrValue <|> denseAttrValue
    "stringLiteral" -> stringAttrValue
    "sym_name" -> stringAttrValue
    "sym_visibility" -> stringAttrValue
    "function_type" -> funcTypeAttrValue
    "callee" -> flatSymbolRefAttrValue
    "indexing_maps" -> arrayAttr affineMapAttrValue
    "iterator_types" -> arrayAttr linalgIteratorTypeAttrValue
    "operandSegmentSizes" -> intArrayAttrValue
    _ -> unexpected $ "Unknown attribute name: " ++ attrNm
ignoreAttrValue = skipMany1 (noneOf ",}")
ignoreAttr attrNm = attrNm `elem` ["overflowFlags", "punctuation"]
attr = (do
    attrNm <- bareId <* char '=' <* spaces
    mAttrVl <-
        if ignoreAttr attrNm
            then ignoreAttrValue $> Nothing
            else Just <$> attrValue attrNm
    case mAttrVl of
        Just attrVl -> return [attrNm :^ attrVl]
        Nothing -> return []) <* whiteSpace tp

dictionaryAttr = concat <$> braces tp (commaSep tp attr)
dictionaryPropAttr = angles tp dictionaryAttr

-- regions
{-
region      ::= `{` entry-block? block* `}`
entry-block ::= operation+
-}
pRegion = whiteSpace tp *>
    (MkRegion <$> braces tp (
            try ((:) <$> (try (entryBlock []) <|> pBlock) <*> many pBlock)
        <|> (whiteSpace tp $> [])))
    <* whiteSpace tp

-- blocks
{-
block           ::= block-label operation+
block-label     ::= block-id block-arg-list? `:`
block-id        ::= caret-id
caret-id        ::= `^` suffix-id
value-id-and-type ::= value-id `:` type

// Non-empty list of names and types.
value-id-and-type-list ::= value-id-and-type (`,` value-id-and-type)*
block-arg-list ::= `(` value-id-and-type-list? `)`
-}
blockLabel = (,) <$> blockId <*> option [] blockArgsList
blockId = caretId
caretId = char '^' *> suffixId
valueIdAndType = MkTv <$> (flip MkVal <$> (valueId <* colon tp) <*> mlirType)
blockArgsList = parens tp (commaSep tp valueIdAndType) <* spaces

entryBlock entryBlockArgs = whiteSpace tp *> (MkBlock "entry" entryBlockArgs <$> many1 pOperation) <* whiteSpace tp
pBlock = whiteSpace tp *> (do
    (blockId', blockParams') <- blockLabel <* char ':' <* whiteSpace tp
    blockOps <- many1 pOperation
    return $ MkBlock blockId' blockParams' blockOps) <* whiteSpace tp

successor = MkSuccessor <$> blockId -- <*> return []

-- types
{-
type ::= type-alias | dialect-type | builtin-type

type-list-no-parens ::=  type (`,` type)*
type-list-parens ::= `(` `)`
                   | `(` type-list-no-parens `)`

function-type ::= (type | type-list-parens) `->` (type | type-list-parens)
-}
typeName = many1 alphaNum
tShape = concreteShape <|> dynamicShape
    where
        dimension = (char '?' $> U) <|> (I . fromInteger <$> integer tp)
        concreteShape = C <$> many1 (dimension <* char 'x')
        dynamicShape = char '*' $> D <* char 'x'
tensorShapeAndType = (,) <$> tShape <*> mlirType
mlirType = (do
    tname <- typeName
    case tname of
        "tensor" -> uncurry MkTensorType <$> angles tp tensorShapeAndType
        _ -> return (MkT tname)
    ) <* spaces

typeListParens = parens tp (commaSep tp mlirType)
functionTypeTuple = (,) <$>
    (singleton <$> mlirType <|> typeListParens)
    <* spaces <* string "->" <* spaces <*>
    (singleton <$> mlirType <|> typeListParens)

functionType = uncurry MkFuncType <$> functionTypeTuple