{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TypeSynonymInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE UndecidableSuperClasses #-}

module Semantics.Capabilities.ConcreteTypeEnvSem where


import Ast

import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Control.Lens hiding (matching)

import Data.Sum
import Semantics.Embedding.Base
import Semantics.Interpreter.Tensor
import Semantics.Interpreter.Loops 
import Semantics.Capabilities.ConcreteTypeEnv
import Data.Maybe
import AstPrinting

class (
    HasSem (MLIRTypes ts) s, HasSemTable ValueId ConcreteType s,
    MLIRTensor tX tXTensor, '[tXTensor] :<: ts, 
    ShowMLIR (MLIRTypes ts))
    => HasConcreteTypeEnvSem tX tXTensor ts s where
    
    concreteTypeEnvSem' :: MOperation -> s -> s
    concreteTypeEnvSem' = applyToMOp (evalConcreteTypeSem' @tX @tXTensor @ts)

    -- shortcut: precondition is that this semantics has to be evaluated _after_ interpreter semantics
    -- custom-made concrete type env sems
    evalConcreteTypeSem' :: Operation -> s -> s
    evalConcreteTypeSem' oprn s =
        let interpEnv = getSemStoreVisible @ValueId @(MLIRTypes ts) s
            ress = oprn ^. results
            getInterpVal res = fromMaybe 
                (error $ showMlir 0 res ++ " not found within " ++ showMlir 0 interpEnv) 
                (lookup' (valName res) interpEnv)
            interpVals = map getInterpVal ress
            valTys = map valType ress
            valIds = map valName ress
            cTyOf ty interpVal = case project @tXTensor @ts interpVal of
                -- only tIntTensor needs special treatment
                Just tv -> CT (getShape @tX tv) (_tensorElemTy ty)
                Nothing -> Other ty
            cTys = zipWith cTyOf valTys interpVals
            newConcreteTypeEnv = insertMany valIds cTys (getSemStore s)
            -- write cTys into the concrete types table for each ress
        in putSemStore newConcreteTypeEnv s

rankIs :: Int -> ConcreteType -> Bool
rankIs n (CT rs _) = length rs == n
rankIs _ _ = False