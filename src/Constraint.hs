{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE StandaloneDeriving #-}
{-# LANGUAGE PatternSynonyms #-}

module Constraint where

import Ast

import Test.QuickCheck
import Text.Regex.Posix
import Control.Monad.State
import Data.Map hiding (map)

import Control.Monad.Reader
import Data.Maybe
import AstPrinting

-- concepts similar to "TypeClasses" in Haskell, or "Constraints" in IRDL, 
-- which is used to define typing (semantic) properties on fuzzers

-- Each constraint corresponds to a subset (or isomorphically a boolean function)
-- Boolean function :: Type -> Bool
-- Subset P(Type) :: Gen Type (samples from the subset)
-- Overall constraint for inputs / outputs are, for constraint c
-- boils down to an intersection of the input and output constraints
-- (treating input constraint as a set, and no constraints as the set of all strings)
    -- mt <- select $ chooseValueWhereUnsafe (inputIs c)
    -- let inputConstraint = if chooseValueWhereUnsafe (inputIs c) then 
    --     inputSet = case Just t -> return t'; Nothing -> arbitrary 
    -- return $ outputIs c `intersect` arbitrary
type TypeId = Int

-- TypeIds interpreted
type ConcreteTypes = Map TypeId Type

data TypeFn a where
    TyConstant :: (Show a, Eq a) => a -> TypeFn a
    WidthOf :: TypeId -> TypeFn Int
deriving instance Show (TypeFn a)
deriving instance Eq (TypeFn a)

c :: (Show a, Eq a) => a -> TypeFn a
c = TyConstant

runTypeFn :: (MonadReader ConcreteTypes m) => TypeFn a -> m a
runTypeFn = \case
    TyConstant x -> return x
    WidthOf i -> widthOfType <$> typeOf i

typeOf :: (MonadReader ConcreteTypes m) => TypeId -> m Type
typeOf tid = do
    assignment <- ask
    if tid `member` assignment
        then return $ assignment ! tid
        else error ("type variable " ++ show tid ++ " not yet evaluated in environment")

data ConstraintLocation = Input | Output

type TypePredicate = Type -> Bool
type InputConstraint = Reader ConcreteTypes TypePredicate
type OutputTypeGen = ReaderT ConcreteTypes Gen Type

data TypeConstraint =
    Is Type
  | IntLike
  | FixedWidthIntLike
  | BoolLike
  | FloatLike
  | Any
  | XorWith TypeId TypeConstraint TypeConstraint
  | WidthGeq (TypeFn Int)
  | WidthGt (TypeFn Int)
  | WidthLt (TypeFn Int)
  | And TypeConstraint TypeConstraint
  | Or TypeConstraint TypeConstraint
    deriving (Show, Eq)
    
(.&) :: TypeConstraint -> TypeConstraint -> TypeConstraint
(.&) = And

(.|) :: TypeConstraint -> TypeConstraint -> TypeConstraint
(.|) = Or

suchThatT :: OutputTypeGen -> TypePredicate -> OutputTypeGen
suchThatT tg p = do
    t <- tg
    if p t
        then return t
        else suchThatT tg p

frequencyT :: [(Int, OutputTypeGen)] -> OutputTypeGen
frequencyT choices =
    let totalWeight = sum (map fst choices)
    in do
        chosenLoc <- lift $ chooseInt (1, totalWeight)
        choices `at` chosenLoc
    where
        at :: [(Int, OutputTypeGen)] -> Int -> OutputTypeGen
        [] `at` loc = error $ show loc ++ " does not correspond to a valid choice."
        ((w, gen) : cs) `at` loc
            | loc > 0 = if loc <= w then gen else cs `at` (loc - w)
            | otherwise = error $ show loc ++ " is an invalid location"

asConstraint :: TypeConstraint -> InputConstraint
asConstraint = \case
    Is ty -> return (== ty)
    IntLike -> return intLike
    FixedWidthIntLike -> return fixedWidthIntLike
    FloatLike -> return floatLike
    BoolLike -> return boolLike
    Any -> return $ const True
    Or tc1 tc2 -> do
        p1 <- asConstraint tc1
        p2 <- asConstraint tc2
        return (\ty -> p1 ty || p2 ty)
    And tc1 tc2 -> do
        p1 <- asConstraint tc1
        p2 <- asConstraint tc2
        return (\ty -> p1 ty && p2 ty)
    XorWith tid tc1 tc2 -> do
        isTc1 <- asConstraint tc1 <*> typeOf tid
        if isTc1
            then asConstraint tc2
            else asConstraint tc1
    WidthGeq wOfT -> do
        minWidth <- runTypeFn wOfT
        return (\ty -> widthOfType ty >= minWidth)
    WidthGt wOfT -> do
        minWidth <- runTypeFn wOfT
        return (\ty -> widthOfType ty > minWidth)
    WidthLt wOfT -> do
        maxWidth <- runTypeFn wOfT
        return (\ty -> widthOfType ty < maxWidth)

typeGen :: TypeConstraint -> OutputTypeGen
typeGen = \case
    Is ty -> return ty
    IntLike -> lift $ frequency [
        (9, genAnyIntType)
      , (1, return $ MkT "index")
        ]
    FixedWidthIntLike -> lift genAnyIntType
    FloatLike -> lift genAnyFloatType
    BoolLike -> return $ MkT "i1"
    Any -> error "cannot pick an _arbitrary_ type!" -- could be: MkT <$> arbitrary
    Or tc1 tc2 -> frequencyT [
        (1, typeGen tc1),
        (1, typeGen tc2)
        ]
    And tc1 tc2 -> do
        env <- ask
        let constraint = runReader (asConstraint tc2) env
        typeGen tc1 `suchThatT` constraint
    XorWith tid tc1 tc2 -> do
        env <- ask
        let (isTc1 :: Bool) = runReader (asConstraint tc1 <*> typeOf tid) env
        if isTc1 then typeGen tc2 else typeGen tc1
    WidthGeq wOfTFn -> do
        w <- runTypeFn wOfTFn
        genTypeWidth (w, min 128 (w*2))
    WidthGt wOfTFn -> do
        w <- runTypeFn wOfTFn
        genTypeWidth (w+1, min 128 (w*2))
    WidthLt wOfTFn -> do
        w <- runTypeFn wOfTFn
        genTypeWidth (1, w-1)
    where
        mkGen :: String -> Gen Int -> Gen Type
        mkGen p gi = MkT . (p ++) . show <$> gi
        genIntType :: (Int, Int) -> Gen Type
        genIntType (a, b) = mkGen "i" $ chooseInt (a, b)
        genFloatType :: (Int, Int) -> Gen Type
        genFloatType (a, b) = mkGen "f" $ elements [w | w <- [32, 64], a <= w, w <= b]
        genAnyIntType :: Gen Type
        genAnyIntType = genIntType (1, 64)
        genAnyFloatType :: Gen Type
        genAnyFloatType = genFloatType (32, 64)
        genTypeWidth :: (MonadTrans t) => (Int, Int) -> t Gen Type
        genTypeWidth (a, b) = lift $ frequency [
            (2, genIntType (a, b)),
            (1, genFloatType (a, b))
            ]

widthOfType :: Type -> Int
widthOfType ty
    | intLike ty || floatLike ty = if typeStr ty == "index" then 64 else read $ tail (typeStr ty)
    | otherwise = error $ "invalid: `widthOfType (" ++ showMlir 0 ty ++ ")"

extractDimension :: Dimension -> Maybe Int
extractDimension (I d) = Just d
extractDimension _ = Nothing

extractConcreteShape :: [Dimension] -> Maybe [Int]
extractConcreteShape = mapM extractDimension

pattern ConcreteShape :: [Dimension] -> Type -> Type
pattern ConcreteShape s t = MkTensorType (C s) t

shapeOfTensorType :: Type -> [Int]
shapeOfTensorType MkTensorType {..} = case _tensorShape of
    C shape -> fromMaybe (error "shapeOfTensorType: shape has dynamic indices") (extractConcreteShape shape)
    D -> error "shapeOfTensorType: shape is dynamic"
shapeOfTensorType _ = error "shapeOfTensorType: not a tensor type"

anyType :: TypePredicate
anyType = const True

intLike :: TypePredicate
intLike MkT {..} = typeStr =~ "(i[0-9]+)|index"
intLike _ = False

indexLike :: TypePredicate
indexLike MkT {..} = typeStr == "index"
indexLike _ = False

fixedWidthIntLike :: TypePredicate
fixedWidthIntLike MkT {..} = typeStr =~ "i[0-9]+"
fixedWidthIntLike _ = False

boolLike :: TypePredicate
boolLike = (== MkT "i1")

floatLike :: TypePredicate
floatLike MkT {..} = typeStr =~ "f[0-9]+"
floatLike _ = False

scalarLike :: TypePredicate
scalarLike MkT {..} = typeStr =~ "i[0-9]+|f[0-9]+|index"
scalarLike _ = False

isTensorType :: TypePredicate
isTensorType MkTensorType {} = True
isTensorType _ = False

isNDTensor :: Int -> Type -> Bool
isNDTensor n ty = case ty of
    MkTensorType (C tShape) _ -> length tShape == n
    _ -> False

intTensorLike ::TypePredicate
intTensorLike MkTensorType {..} = intLike _tensorElemTy
intTensorLike _ = False

floatTensorLike :: TypePredicate
floatTensorLike MkTensorType {..} = floatLike _tensorElemTy
floatTensorLike _ = False