{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, 
             FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Interpreter.Scf where

import Semantics.Interpreter.Arith
import Semantics.Utils
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.Scope
import Semantics.Interpreter.Base

import Polysemy
import Prelude hiding ((<=), (<))
import Polysemy.Fail
import Data.Sum
import AstPrinting
import Semantics.Interpreter.UB
import Semantics.Embedding.Scf

interpretScf :: forall tInt a ts t (r :: EffectRow) . (
    t ~ MLIRTypes ts, Poisonable t, ShowMLIR t, '[tInt] :<: ts, 
    MLIRInt tInt, MLIRScf tInt, Lattice t)
    => Members '[Scope, Assignment t, Fail] r => Sem (Scf t ': r) a -> Sem r a
interpretScf = interpretH $ \case
    If' ress [vcond] ifRgn elseRgn -> propagatePoisonH ress [vcond] $ do
        [cond] <- readValU @tInt @ts [vcond]
        rs <- withinScope Standard $ execTSimple $ if_ cond (\() -> ifRgn []) (\() -> elseRgn [])
        --     if iEq cond true then
        --          ifRgn []
        --     else
        --         elseRgn []
        ress ^:=*# rs
    ScfYield vis -> readVal vis >>= pureT
    _ -> error "scf: unimplemented operation."