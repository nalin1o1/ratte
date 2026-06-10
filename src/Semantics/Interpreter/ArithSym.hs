{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE StandaloneDeriving #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# OPTIONS_GHC -Wno-missing-methods #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Semantics.Interpreter.ArithSym where

import Ast
import Semantics.Interpreter.Arith

-- IDEA: 
-- keep symbolic expressions for each variable as we generate 
-- (with variables for the function variables)

-- when we reach a expression with preconditions, we store the 
-- constraint as a symbolic predicate

data IType = SIntType Int | SIndexType deriving Eq

data SIntExpr a where
    --      sid    width/ty symbolic int
    SInt :: Int -> IType -> SIntExpr a

    -- this is the as the MLIRInt interface
    CConstant :: AttrValue -> SIntExpr a -- concrete int value
    SAddi :: SIntExpr a -> SIntExpr a -> SIntExpr a
    SAdduiExtended :: SIntExpr a -> SIntExpr a -> SIntExpr (a, a)
    SSubi :: SIntExpr a -> SIntExpr a -> SIntExpr a
    SMuli :: SIntExpr a -> SIntExpr a -> SIntExpr a

    -- projections for symbolic exprs
    SFst :: SIntExpr (a, a) -> SIntExpr a
    SSnd :: SIntExpr (a, a) -> SIntExpr a
deriving instance Eq (SIntExpr a)

instance MLIRInt SIntExpr where
    constanti_ :: AttrValue -> SIntExpr a
    constanti_ = CConstant
    addi_ :: SIntExpr a -> SIntExpr a -> SIntExpr a
    addi_ = SAddi
    subi_ :: SIntExpr a -> SIntExpr a -> SIntExpr a
    subi_ = SSubi
    muli_ :: SIntExpr a -> SIntExpr a -> SIntExpr a
    muli_ = SMuli

instance MLIRIntBool SIntExpr SIntExpr where
    adduiExtended_ :: SIntExpr a -> SIntExpr a -> (SIntExpr a, SIntExpr a)
    adduiExtended_ s1 s2 = (SFst $ SAdduiExtended s1 s2, SSnd $ SAdduiExtended s1 s2)

data SPredicate a where
    SEq :: a -> a -> SPredicate a
    SAnd :: SPredicate a -> SPredicate a -> SPredicate a
    SOr :: SPredicate a -> SPredicate a -> SPredicate a
    SNot :: SPredicate a -> SPredicate a

-- eval: calls the implementation when we get given the concrete values
evalIntExpr :: forall tInt. (MLIRInt tInt, MLIRIntBool tInt tInt) => SIntExpr (tInt ()) -> [tInt ()] -> tInt ()
evalIntExpr (CConstant av) _ = constanti_ av
evalIntExpr (SInt i _) vis = vis !! i
evalIntExpr (SAddi e1 e2) vis = addi_ (evalIntExpr @tInt e1 vis) (evalIntExpr @tInt e2 vis)
evalIntExpr (SFst (SAdduiExtended e1 e2)) vis = fst $ adduiExtended_ @tInt @tInt (evalIntExpr @tInt e1 vis) (evalIntExpr @tInt e2 vis)
evalIntExpr (SSnd (SAdduiExtended e1 e2)) vis = snd $ adduiExtended_ @tInt @tInt (evalIntExpr @tInt e1 vis) (evalIntExpr @tInt e2 vis)
evalIntExpr (SSubi e1 e2) vis = subi_ (evalIntExpr @tInt e1 vis) (evalIntExpr @tInt e2 vis)
evalIntExpr (SMuli e1 e2) vis = muli_ (evalIntExpr @tInt e1 vis) (evalIntExpr @tInt e2 vis)
evalIntExpr _ _ = error "evalIntExpr: not evaluated"

-- turn symbolic predicate exprs into actual predicates
evalPredicate :: Eq b => (forall a. SIntExpr a -> [Value] -> a) -> SPredicate (SIntExpr b) -> [Value] -> Bool
evalPredicate evalExpr predExpr vs = case predExpr of
    SEq e1 e2 -> evalExpr e1 vs == evalExpr e2 vs
    SAnd p1 p2 -> evalPredicate evalExpr p1 vs && evalPredicate evalExpr p2 vs
    SOr p1 p2 -> evalPredicate evalExpr p1 vs || evalPredicate evalExpr p2 vs
    SNot p -> not $ evalPredicate evalExpr p vs