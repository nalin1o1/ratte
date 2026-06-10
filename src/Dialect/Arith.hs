{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE LiberalTypeSynonyms #-}
{-# LANGUAGE TypeApplications #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Redundant list comprehension" #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Redundant list comprehension" #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Dialect.Arith where

import Dialect.Builtin
import Ast
import MLIRGen
import Dialect.General
import Constraint
import Dialect.OpDefn
import Semantics.Capabilities
import Semantics.Embedding.InterpEffects.Scope

import Test.QuickCheck hiding (arbitrary, Result)

import Control.Lens hiding (index, (#))
import Prelude hiding ((*))
import Data.Int
import Data.Word
import Semantics.ScopedTable

import Prelude hiding ((*))
import AstPrinting
import Semantics.Embedding
import Semantics.Interpreter.Arith ( MLIRInt(reprVal), MLIRIndex )
import Semantics.Interpreter.Types.IntImpl ( minSigned, maxSigned )
import Semantics.Interpreter.Base ( unsafeProject )
import Data.Sum
import Data.Maybe

genArithConstant' :: (
    Arbitrary a, HasVarId s, HasTypeEnv s
    ) => Type -> (a -> AttrValue) -> MLIRGen' s [Value]
genArithConstant' ty mkAttr = do
    vc <- liftMLIRGen arbitrary
    operation' "arith.constant" [] ["value" :^ mkAttr vc] ([]-->[ty]) []

genArithConstant :: (
    Arbitrary a, HasVarId s, HasTypeEnv s
    ) => Type -> (a -> AttrValue) -> MLIRGen s MOperation
genArithConstant ty mkAttr = getOps $ genArithConstant' ty mkAttr

genArithConstantI :: (HasVarId s, HasTypeEnv s) => Int -> MLIRGen s MOperation
genArithConstantI width =
    let i_w = i_ width
        toSigned :: Int -> Integer -> Integer
        toSigned w i
            | i >= 2^(w-1) = i - 2^w
            | otherwise = i
        narrowTo :: Int -> Integer -> Integer
        narrowTo w = toSigned w . (`mod` 2 ^ w)
    in genArithConstant i_w (\(a :: Int64) -> IntegerAttr i_w (narrowTo width (fromIntegral a)))

genArithConstantIndex :: (HasVarId s, HasTypeEnv s
    ) => MLIRGen s MOperation
genArithConstantIndex = genArithConstant Index (\(a :: Word64) -> IntegerAttr Index (fromIntegral a))

genArithConstantF64 :: (HasVarId s, HasTypeEnv s
    ) => MLIRGen s MOperation
genArithConstantF64 = genArithConstant F64 (FloatAttr F64)

-- operations without undefined behaviours
arithDescs :: DialectDesc
arithDescs = MkDialectDesc "arith" $
    [singlyPolymorphic IntLike (2, 1) opName | opName <-
        ["addi", "andi", "maxsi", "maxui", "minsi", "minui", "muli",
         "ori", "subi", "xori"]] ++
      -- temp constraint: there is the bug `addui-extended-lowering...` preventing indices from being used
      -- temp constraint: there is the bug `addui-extended-lowering...` preventing indices from being used
      -- also see `crash-type-conversion` for the reasoning behidn the below restrictions.
      -- also see `crash-type-conversion` for the reasoning behidn the below restrictions.
    [ "addui_extended" <-: [0#FixedWidthIntLike, 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, t "i1"]
    , "mulsi_extended" <-: [0#FixedWidthIntLike, 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, 0#FixedWidthIntLike]
    , "mului_extended" <-: [0#IntLike, 0#IntLike] ~> [0#IntLike, 0#IntLike]
    , "extsi" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
    , "extui" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
    , "trunci" <-: [0 # FixedWidthIntLike .& WidthGt (c 1)] ~> [1 # FixedWidthIntLike .& WidthLt (WidthOf 0)]
    , "select" <-: [t "i1", 0#Any, 0#Any] ~> [0#Any]
    , "index_cast" <-: [0 # FixedWidthIntLike .| Is Index] ~> [1 # XorWith 0 FixedWidthIntLike (Is Index)]
    , "index_castui" <-: [0 # FixedWidthIntLike .| Is Index] ~> [1 # XorWith 0 FixedWidthIntLike (Is Index)]
    ]

-- also define any extra operations here
absf :: (HasVarId s, HasTypeEnv s) => Value -> Type -> MLIRGen' s [Value]
absf fv ft = do
    [zerof] <- operation' "arith.constant" [] ["value" :^ FloatAttr ft 0.0] ([]-->[ft]) []
    [n1f] <- operation' "arith.constant" [] ["value" :^ FloatAttr ft (-1.0)] ([]-->[ft]) []
    [negFv] <- operation' "arith.mulf" [fv, n1f] [] ([ft, ft]-->[ft]) []
    [geqZero] <- operation' "arith.cmpf" [fv, zerof] ["predicate" :^ IntegerAttr I64 2] ([ft, ft]-->[I1]) []
    operation' "arith.select" [geqZero, fv, negFv] [] ([I1, ft, ft]-->[ft]) []

safeFptoui :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
safeFptoui = do
    ft <- chooseValueWhereUnsafe @ValueId floatLike
    fv <- valOfType ft
    it <- chooseValueWhereUnsafe @ValueId fixedWidthIntLike
    getOps $ do
        [posf] <- absf fv ft
        operation' "arith.fptoui" [posf] [] ([ft]-->[it]) []

cmpi :: (HasVarId s, HasTypeEnv s) => Integer -> MLIRGen s MOperation
cmpi flag
    | 0 <= flag && flag < 10 = do
        Single cmpiFlagless <- standardGenerator "arith" $ "cmpi" <-: [0#IntLike, 0#IntLike] ~> [t "i1"]
        return $ Single (cmpiFlagless & attrs .~ ["predicate" :^ IntegerAttr I64 flag])
    | otherwise = genError $ "flag for arith.cmpi must be between 0 and 9. Got " ++ show flag

-- wrapper to make operations with ub safe
safeShift :: (HasVarId s, HasTypeEnv s) => String -> MLIRGen s MOperation
safeShift opName = do
    ty <- chooseValueWhereUnsafe @ValueId intLike
    let shiftLimitVal :: Integer = fromIntegral $ widthOfType ty - 1
    valToShift <- valOfType ty
    shiftBy <- valOfType ty -- must be same type as shfited val
    getOps $ do
        [zero] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty 0] ([]-->[ty]) []
        [shiftLimit] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty shiftLimitVal] ([]-->[ty]) []
        -- shift amounts are interpreted as unsigned
        [shiftByLeqLimit] <- operation' "arith.minui" [shiftBy, shiftLimit] [] ([ty, ty]-->[ty]) []
        [shiftBySafe] <- operation' "arith.maxui" [shiftByLeqLimit, zero] [] ([ty, ty]-->[ty]) []
        operation' opName [valToShift, shiftBySafe] [] ([ty, ty]-->[ty]) []

data Signedness = Signed | Unsigned deriving (Show, Eq)

safeIntDiv :: (HasVarId s, HasTypeEnv s, Scoping s) => Signedness -> Integer -> TypePredicate -> String -> MLIRGen s MOperation
safeIntDiv sgn replace tyCls opName = do
    ty <- chooseValueWhereUnsafe @ValueId tyCls
    operand <- valOfType ty
    dividend <- valOfType ty
    getOps $ do
        [constZero] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty 0] ([]-->[ty]) []
        [constReplace] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty replace] ([]-->[ty]) []
        [zeroDividend] <- operation' "arith.cmpi" [dividend, constZero] ["predicate" :^ IntegerAttr I64 0] ([ty, ty]-->[I1]) []
        operation' "scf.if" [zeroDividend] [] ([I1]-->[ty]) [
            region Standard [
                block' "bb0" [] $ do
                    [resVal] <- operation' opName [operand, constReplace] [] ([ty, ty]-->[ty]) []
                    operation' "scf.yield" [resVal] [] ([ty]-->[]) []
                ],
            region Standard [
                block' "bb0" [] $ do
                    let minNumVal :: Integer = - (2 ^ (widthOfType ty - 1))
                    [n1] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty (-1)] ([]-->[ty]) []
                    [minNum] <- operation' "arith.constant" [] ["value" :^ IntegerAttr ty minNumVal] ([]-->[ty]) []
                    [dividendIsN1] <- operation' "arith.cmpi" [dividend, n1] ["predicate" :^ IntegerAttr I64 0] ([ty, ty]-->[I1]) []
                    [operandIsMinNum] <- operation' "arith.cmpi" [operand, minNum] ["predicate" :^ IntegerAttr I64 0] ([ty, ty]-->[I1]) []
                    [hasUnderFlowUb] <- operation' "arith.andi" [dividendIsN1, operandIsMinNum] [] ([I1, I1]-->[I1]) []
                    [resVal] <- if sgn == Unsigned
                        then operation' opName [operand, dividend] [] ([ty, ty]-->[ty]) []
                        else operation' "scf.if" [hasUnderFlowUb] [] ([I1]-->[ty]) [
                            region Standard [
                                block' "bb0" [] $ do
                                    [safeVal] <- operation' opName [operand, constReplace] [] ([ty, ty]-->[ty]) []
                                    operation' "scf.yield" [safeVal] [] ([ty]-->[]) []
                            ],
                            region Standard [
                                block' "bb0" [] $ do
                                    [normalVal] <- operation' opName [operand, dividend] [] ([ty, ty]-->[ty]) []
                                    operation' "scf.yield" [normalVal] [] ([ty]-->[]) []
                            ]
                            ]
                    operation' "scf.yield" [resVal] [] ([ty]-->[]) []
                ]
            ]

arithConstants :: (HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
arithConstants = [
              genArithConstantI 1
            , genArithConstantI 8
            , genArithConstantI 16
            , genArithConstantI 32
            , genArithConstantI 64
            , genArithConstantIndex
            -- , genArithConstantF64
            ]

arithGens :: (HasVarId s, HasTypeEnv s, Scoping s) => [MLIRGen s MOperation]
arithGens =
       [safeIntDiv Unsigned 1 intLike ("arith." ++ opName) | opName <-
        ["ceildivui", "divui", "remui"]]
    ++ [safeIntDiv Signed 1 intLike ("arith." ++ opName) | opName <-
        [{-"ceildivsi", -}"floordivsi", "divsi", "remsi"]] -- ceildivsi has a bug currently
    ++ [safeShift ("arith." ++ opName) | opName <-
        ["shli", "shrsi", "shrui"]]
    ++ [cmpi flag | flag <- [0..9]]
    ++ arithConstants
    ++ standardGenerators arithDescs

{- 
    unspported floating point stuff:
    arith.truncf (arith::TruncFOp) -- output *maybe* needs to be narrower? (check this)
    "cmpf" <-: [0#FloatLike, 0#FloatLike] ~> [t "i1"]
    [singlyPolymorphic FloatLike (2, 1) opName | opName <-
        ["addf", "mulf", "subf"]] ++ -- may cause ub when e.g. -1 - (sitofp minInt)
    arith.remf
    arith.divf
    arith.extf (arith::ExtFOp) -- output needs to be wider
    arith.bitcast (arith::BitcastOp) -- output and input width needs to be the same
    arith.cmpf (arith::CmpIOp) -- need predicate attribute
    arith.minimumf/maximumf ops not accepted by current version of mlir-opt
    these also requires the input to be >= 0.
    "uitofp" <-: [0#IntLike] ~> [1#FloatLike `And` WidthGeq (WidthOf 0)]
    "fptoui" <-: [0#IntLike] ~> [1#FloatLike `And` WidthGeq (WidthOf 0)]
    -- these could cause Ubs when used together. We leave them out until we have the interpreter working
      "negf" <-: [0#FloatLike] ~> [0#FloatLike] -- ub on: fptosi -minInt
    , "sitofp" <-: [0#IntLike] ~> [1#FloatLike .& WidthGeq (WidthOf 0)]
    , "fptosi" <-: [0#FloatLike] ~> [1#FixedWidthIntLike .& WidthGeq (WidthOf 0)]
-}

createIntConstant :: (HasVarId s, HasTypeEnv s) => Type -> Integer -> MLIRGen' s Value
createIntConstant ty i
    | intLike ty = head <$> operation' "arith.constant" [] ["value" :^ IntegerAttr ty i] ([]-->[ty]) []
    | otherwise = error "createIntConstant: type should be an integer"

intValWhere :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Type -> (Integer -> Bool) -> MLIRGen' s (Maybe Value)
intValWhere ty p =
    let typeEnvError vid tyEnv semEnv = error $
               showMlir 0 vid
            ++ ": expected to be within the type-env, but it is not. Current TypeEnv:\n"
            ++ showMlir 0 tyEnv
            ++ "\nCurrent SemEnv:"
            ++ showMlir 0 semEnv
    in do
        -- find valIds matching both the type and value
        tyEnv <- liftMLIRGen $ getVisible @ValueId @Type
        tyEnvAll <- liftMLIRGen $ useSem @ValueId @Type
        semEnvAll <- liftMLIRGen $ useSem @ValueId @t
        mvid <- liftMLIRGen $ chooseKeyWhere @ValueId @t
            (\vid v' ->
                   -- v' is a tInt
                   isJust (project @tInt @ts v')
                   -- v' satisfies predicate
                && Just True == (p . reprVal @tInt <$> project @tInt @ts v')
                   -- v' is in the type env
                && fromMaybe (typeEnvError vid tyEnvAll semEnvAll) (lookup' vid tyEnv) == ty
            )
        return (MkVal ty <$> mvid)

intValEq :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Type -> Integer -> MLIRGen' s Value
intValEq ty v =
    do
        mvid <- intValWhere @tInt @ts ty (== v)
        case mvid of
            Just vid -> return vid
            Nothing -> createIntConstant ty v

intValsEq :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Type -> [Integer] -> MLIRGen' s [Value]
intValsEq ty = mapM (intValEq @tInt @ts ty)

intValNEq :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Type -> [Integer] -> MLIRGen' s Value
intValNEq ty vs =
    do
        mvid <- intValWhere @tInt @ts ty (`notElem` vs)
        case mvid of
            Just vid -> return vid
            Nothing -> liftMLIRGen (anythingButM 100 vs) >>= createIntConstant ty

intValNEqRange :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Int -> Int -> Type -> [Integer] -> (Integer, Integer) -> MLIRGen' s Value
intValNEqRange 0 _ ty vs range =
    error $
           "intValNEqRange: could not find a value for type "
        ++ showMlir 0 ty
        ++ " in range "
        ++ show range
        ++ " that is not in the set "
        ++ show vs
intValNEqRange nr1 nr2 ty vs range = do
    i <- liftMLIRGen $ chooseIntegerM range
    if i `elem` vs then intValNEqRange @tInt @ts (nr1-1) nr2 ty vs range
    else intValEq @tInt @ts ty i

intValBetween :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => Type -> (Integer, Integer) -> MLIRGen' s Value
intValBetween ty range = do
    i <- liftMLIRGen $ chooseIntegerM range
    intValEq @tInt @ts ty i

semShift :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasVarId s, HasTypeEnv s) => TypePredicate -> String -> MLIRGen s MOperation
semShift tyCls opName = do
    ty <- chooseValueWhereUnsafe @ValueId tyCls
    let shiftLimitVal :: Integer = fromIntegral $ widthOfType ty - 1
    valToShift <- valOfType ty
    getOps $ do
        shiftBy <- intValBetween @tInt @ts ty (0, shiftLimitVal)
        operation' opName [valToShift, shiftBy] [] ([ty, ty]-->[ty]) []

semIntDiv :: forall tInt ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s,
    HasVarId s, HasTypeEnv s) => Signedness -> TypePredicate -> String -> MLIRGen s MOperation
semIntDiv sgn tyCls opName = do
    ty <- chooseValueWhereUnsafe @ValueId (\ty -> tyCls ty && widthOfType ty > 1)
    operand <- valOfType ty
    dividendVal <- valueOfUnsafe @ValueId @t (valName operand)
    let w = widthOfType ty
        validRange = (minSigned w, maxSigned w) -- repr is always signed!
        dividendValI = (reprVal . unsafeProject @tInt @ts) dividendVal
    if sgn == Signed && (dividendValI == minSigned w) then getOps $ do
        dividend <- intValNEqRange @tInt @ts 10 10 ty [0, -1] validRange
        operation' opName [operand, dividend] [] ([ty, ty]-->[ty]) []
    else getOps $ do
        dividend <- intValNEqRange @tInt @ts 10 10 ty [0] validRange
        operation' opName [operand, dividend] [] ([ty, ty]-->[ty]) []

arithSemGens :: forall tInt tIndex ts t s. (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt, MLIRIndex tIndex, '[tInt, tIndex] :<: ts,
    HasSem t s,
    HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
arithSemGens =
       [semIntDiv @tInt @ts Unsigned fixedWidthIntLike ("arith." ++ opName) | opName <-
        ["ceildivui", "divui", "remui"]]
    ++ [semIntDiv @tInt @ts Signed fixedWidthIntLike ("arith." ++ opName) | opName <-
        ["floordivsi", "divsi", "remsi"]] -- "ceildivsi" has a bug
    ++ [semShift @tInt @ts fixedWidthIntLike ("arith." ++ opName) | opName <-
        ["shli", "shrsi", "shrui"]]
    ++ [semIntDiv @tIndex @ts Unsigned indexLike ("arith." ++ opName) | opName <-
        ["ceildivui", "divui", "remui"]]
    ++ [semIntDiv @tIndex @ts Signed indexLike ("arith." ++ opName) | opName <-
        ["floordivsi", "divsi", "remsi"]] 
    ++ [semShift @tIndex @ts indexLike ("arith." ++ opName) | opName <-
        ["shli", "shrsi", "shrui"]]