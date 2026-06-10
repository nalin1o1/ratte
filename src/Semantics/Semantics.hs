{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE UndecidableSuperClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# OPTIONS_GHC -Wall #-}

module Semantics.Semantics where

import Ast
import MLIRGen
import Semantics.Capabilities

-- quickcheck tests
import AstPrinting

import Control.Monad.State.Lazy hiding (modify, State)
import Semantics.Capabilities.ConcreteTypeEnvSem
import Debug.Trace

withWriterFailableSem :: forall s t.
    (HasOStream s, ShowMLIR t, HasSem t s)
    => (MOperation -> s -> Either String (String, s)) -> MLIRGen s MOperation -> MLIRGen s MOperation
withWriterFailableSem evalSem mog = do
    mop <- mog
    debugMode <- view debug
    sem <- 
        if debugMode then trace ("Evaluating semantics of: " ++ AstPrinting.showList (retrieve mop)) $ evalSem mop <$> get
                     else evalSem mop <$> get
    case sem of
        Left err -> genSemError @ValueId @t (
            "Error when evaluating semantics of: " ++ AstPrinting.showList (retrieve mop) ++ ": \n" ++ err)
        Right (os, s') ->
            if os /= mempty
                then put (writeToStream os s')
                else put s'
    return mop

withSimpleStateSem :: (MOperation -> s -> s) -> MLIRGen s MOperation -> MLIRGen s MOperation
withSimpleStateSem evalSem mog = do
    mop <- mog
    modify (evalSem mop)
    return mop

inSequence :: (MLIRGen s MOperation -> MLIRGen s MOperation) -> MLIRGen s [MOperation] -> MLIRGen s [MOperation]
inSequence evalSem mogs = do
    Seq mops <- evalSem (Seq <$> mogs)
    return mops

-- Tensor value kind semantics
withUsageSem :: (HasUsageStatus s) => MLIRGen s MOperation -> MLIRGen s MOperation
withUsageSem = withSimpleStateSem usageStatusSem

-- Tensor concrete type semantics
withConcreteTypeSem :: (HasConcreteTypeEnv s) => MLIRGen s MOperation -> MLIRGen s MOperation
withConcreteTypeSem = withSimpleStateSem concreteTypeEnvSem

withConcreteTypeSem' :: forall tX tXTensor ts s. (HasConcreteTypeEnvSem tX tXTensor ts s) => MLIRGen s MOperation -> MLIRGen s MOperation
withConcreteTypeSem' = withSimpleStateSem (concreteTypeEnvSem' @tX @tXTensor @ts)