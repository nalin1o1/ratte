{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE StandaloneDeriving #-}
{-# LANGUAGE DeriveFunctor #-}
{-# LANGUAGE PatternSynonyms #-}

module Ast where

import Control.Lens hiding (op)
import Data.Maybe

{-
-- MLIRValue is a union of all the registered types:
data MLIRValue =
    Undef |
    Poison |
    Int32 Integer |
    Int64 Integer |
    ... more types, e.g. from BuiltIn 
-}

data Dimension = U | I Int 
    deriving (Show, Eq, Ord)
data Shape a = D | C a
deriving instance (Eq a) => Eq (Shape a)
deriving instance (Ord a) => Ord (Shape a)
deriving instance (Show a) => Show (Shape a)
deriving instance Functor Shape
instance Applicative Shape where
    pure = C
    C f <*> C a = C (f a)
    _ <*> _ = D
type TensorShape = Shape [Dimension]

type Symbol = String

{-
-- generic-form MLIR grammar
operation             ::= op-result-list? generic-operation trailing-location?
op-result-list        ::= op-result (`,` op-result)* `=`
op-result             ::= value-id (`:` integer-literal)?
generic-operation     ::= string-literal `(` value-use-list? `)`  successor-list?
                          dictionary-properties? region-list? dictionary-attribute?
                          `:` function-type
successor-list        ::= `[` successor (`,` successor)* `]`
successor             ::= caret-id (`:` block-arg-list)?
dictionary-properties ::= `<` dictionary-attribute `>`
region-list           ::= `(` region (`,` region)* `)`
dictionary-attribute  ::= `{` (attribute-entry (`,` attribute-entry)*)? `}`
trailing-location     ::= `loc` `(` location `)`
-}

-- encoding of MLIR grammar
data Type =
    MkT { typeStr :: String } |
    MkFuncType {fromT :: [Type], toT :: [Type]} |
    MkTensorType {_tensorShape :: TensorShape, _tensorElemTy :: Type}
    deriving (Show, Eq, Ord)
makeLenses ''Type

newtype ValueId = MkId { idx :: Int }
    deriving (Show, Eq, Ord)
data Value = MkVal { valType :: Type, valName :: ValueId }
    deriving (Show, Eq, Ord)
type Result = Value

data Attribute = (:^) {
    attrName :: String,
    attrVal :: AttrValue
} deriving (Show, Eq)

data DenseConstant =
    Int1D [Integer] | Int2D [[Integer]] | Int3D [[[Integer]]] | Int4D [[[[Integer]]]] | Int5D [[[[[Integer]]]]] |
    Float1D [Double] | Float2D [[Double]] | Float3D [[[Double]]] | Float4D [[[[Double]]]] | Float5D [[[[[Double]]]]]
    deriving (Show, Eq)

-- first starting with some basic affine maps: i.e. no expressions, just ids 
newtype AffineVar = MkAffineVar { affineVarName :: Int }
    deriving (Show, Ord, Eq)
data AffineMap = MkAffineMap { affineInput :: [AffineVar], affineOutput :: [AffineVar] }
    deriving (Show, Eq)

data AttrValue =
      IntegerAttr { getIntAttrTy :: Type, getIntAttrVal :: Integer }
    | StringAttr { getStrAttr :: String }
    | FloatAttr { getFloatAttrTy :: Type, getFloatAttrVal :: Double }
    | TypeAttr { getTypeAttr :: Type }
    | ArrayAttr { getArrayAttr :: [AttrValue] }
    | FlatSymbolRefAttr { getFlatSymbolRefAttr :: String }
    | DenseAttr { getDenseAttrTy :: Type, getDenseAttrVal :: DenseConstant }
    | DenseIntArrayAttr { getIntWidth :: Int, getIntArrSize :: Int, getIntsRawData :: [Integer] }
    | DenseFloatArrayAttr { getFloatWidth :: Int, getFloatArrSize :: Int, getFloatsRawData :: [Double] }
    | AffineMapAttr { getAffineMap :: AffineMap }
    {- ... and more attrs -}
    deriving (Show, Eq)

arrayI :: Int -> [Integer] -> AttrValue
arrayI iwidth is = DenseIntArrayAttr iwidth (length is) is

data OperationT = MkOpT {
    from :: [Type],
    to :: [Type]
} deriving (Show, Eq)

(-->) :: [Type] -> [Type] -> OperationT
(-->) = MkOpT

infix 9 -->

{-
block           ::= block-id block-arg-list? `:` operation+
block-id        ::= `^` suffix-id
value-id-and-type ::= value-id `:` type

// Non-empty list of names and types.
value-id-and-type-list ::= value-id-and-type (`,` value-id-and-type)*

block-arg-list ::= `(` value-id-and-type-list? `)`
-}
newtype TypedValueId = MkTv { getVal :: Value } deriving (Show, Eq) -- MkTv {getVal :: ValueId, getTy :: Type} deriving (Show, Eq)
type BlockName = String
data Block = MkBlock {
    blockName :: BlockName,
    blockArgs :: [TypedValueId],
    ops :: [Operation] -- must be nonempty
} deriving (Show, Eq)

{-
region      ::= `{` entry-block? block* `}`
entry-block ::= operation+
-}
newtype Region = MkRegion {
    -- regionArgs :: [TypedValueId],
    blocks :: [Block]    -- first block must be nonempty
} deriving (Show, Eq)

newtype Successor = MkSuccessor {
    succName :: BlockName
    --, succArgs :: [TypedValueId]
} deriving (Show, Eq)

data Operation = MkOp {
    _results :: [Result],
    _name :: String,
    _operands :: [Value], -- must be defined previously, and matches type 
    _successors :: [Successor], -- successor (this needs generation of CFGs. Not dealing with this now.)
    _regions :: [Region],
    _attrs :: [Attribute],
    _opT :: OperationT
    } deriving (Show, Eq)
makeLenses ''Operation

hasAttr' :: [Attribute] -> String -> (AttrValue -> Bool) -> Bool
hasAttr' attrs' attrNm valueCond = maybe False valueCond (getAttr' attrs' attrNm)

getAttr' :: [Attribute] -> String -> Maybe AttrValue
getAttr' attrs' attrNm = case filter (\o -> attrName o == attrNm) attrs' of
    a : _ -> Just $ attrVal a
    [] -> Nothing

hasAttr :: Operation -> String -> (AttrValue -> Bool) -> Bool
hasAttr op attrNm valueCond = maybe False valueCond (op `getAttr` attrNm)

getAttr :: Operation -> String -> Maybe AttrValue
getAttr op = getAttr' (op ^. attrs)

getAttrUnsafe :: Operation -> String -> AttrValue
getAttrUnsafe op attrNm = fromMaybe (error $ "Attribute not found: " ++ attrNm) $ getAttr op attrNm

-- =================== Custom IR for generation only ===================
data MOperation = Single Operation | Seq [MOperation] deriving (Eq, Show)
makeLenses ''MOperation

instance Semigroup MOperation where
    (<>) :: MOperation -> MOperation -> MOperation
    x <> Seq [] = x
    Seq [] <> x = x

    Single mo1 <> Single mo2 = Seq [Single mo1, Single mo2]
    Single mo1 <> Seq mos = Seq $ Single mo1 : mos
    Seq mos <> Single mo2 = Seq $ mos ++ [Single mo2]
    Seq mos <> Seq mos' = Seq $ mos ++ mos'

instance Monoid MOperation where
    mconcat = Seq
    mempty = Seq []

getFirstBlockOps :: Region -> [Operation]
getFirstBlockOps rgn = case rgn of
    MkRegion {blocks = b : _} -> ops b
    MkRegion {blocks = []   } -> []

-- could also use monoid ops (defined above) for collapse
collapse :: [MOperation] -> [Operation]
collapse = concatMap retrieve

retrieve :: MOperation -> [Operation]
retrieve mop = case mop of
    Single op' -> [op']
    Seq ops' -> concatMap retrieve ops'

applyToMOp :: (Operation -> s -> s) -> MOperation -> s -> s
applyToMOp f' os = applyToOps f' (retrieve os)
    where
        applyToOps :: (Operation -> s -> s) -> [Operation] -> s -> s
        applyToOps f (o : oprns) s = applyToOps f oprns (f o s)
        applyToOps _ [] s = s

getLastOp :: MOperation -> Operation
getLastOp = last . retrieve

setLastOp :: MOperation -> Operation -> MOperation
setLastOp mop op = retrieve mop & \ops' -> Seq $ map Single (init ops' ++ [op])

(-:) :: MOperation -> Operation -> MOperation
Single o -: newOp = Seq [Single o, Single newOp]
Seq os -: newOp = Seq $ os ++ [Single newOp]