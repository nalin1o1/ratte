{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Interpreter.Base where

import AstPrinting
import Ast
import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects

import Polysemy
import Polysemy.Fail
import Polysemy.State
import Polysemy.Writer
import Data.Sum
import Data.Maybe
import Control.Monad
import Semantics.Capabilities.Scoping
import Data.Functor
import Prelude hiding ((<), (<=))
import Semantics.Capabilities.BlockCalls
import Data.Function
import Semantics.Capabilities.FunctionTable
import Semantics.Utils

runAssignment :: forall t s (r :: EffectRow) a.
    (ShowMLIR t, HasSem t s, Members '[Fail, State s] r) => Sem (Assignment t ': r) a -> Sem r a
runAssignment = interpret $ \case
        Assign vid v -> do
            vtable <- useInterpSem @t
            modify (putSemStore (reassign vid v vtable)) >> return []
        MultiAssign vids vs -> runAssignment (zipWithM_ assign vids vs) >> return []
        AssignValue res v -> runAssignment $ valName res `assign` v
        MultiAssignValue ress vs -> runAssignment (zipWithM_ assignValue ress vs) >> return []
        SafeAssignValue res v -> case v of
            Left e -> fail e
            Right v' -> runAssignment $ valName res `assign` v'
        ReadVal is' -> do
            vtable <- useInterpSem @t
            let lookupResult = lookups is' $ mlirVisible vtable
            case lookupResult of
                Nothing -> readValError @t @s is'
                Just vs' -> return vs'

-- symbolic semantics for preconditions on regions.
-- region arguments are treated as symbolic values.
-- suppose
-- a := op(r1, ..., rn) defined
-- is interpreted into
-- a := cstr,
-- meaning a has symbolic value cstr,

-- furthermore, to guarantee well-definedness of the region,
-- we need:
-- rgn_cstr => prog defined
-- ------------------------------------------------------------------
-- rgn_cstr ^ cstr => (prog; (v1, ... vn) := op(r1, ..., rn)) defined
runAssignmentSym :: forall t s (r :: EffectRow) a. (
    ShowMLIR t, HasSem t s, Members '[Fail, State s] r) => Sem (Assignment t ': r) a -> Sem r a
runAssignmentSym = undefined
    -- store into the symbolic state (can just use runAssignment)
    -- just do this right now and see what else is needed!
    -- others: also need to keep track of validity conditions for the whole region?!

runScope :: forall s (r :: EffectRow) a . (Scoping s, Members '[State s, Fail] r) => Sem (Scope ': r) a -> Sem r a
runScope = interpretH $ \case
    WithinScope scopeTy ma -> do
        maT <- runT ma <&> runScope
        raise $ modify (sNewScope scopeTy) *> maT <* modify sCloseScope
    EnterScope scopeTy -> modify (sNewScope scopeTy) >>= pureT
    ExitScope -> modify sCloseScope >>= pureT

runBlockCall :: forall t s (r :: EffectRow) w a . (
    HasBlockCalls [t] (Sem r [t]) s, ShowMLIR t,
    Members (BlockCallEffects w s) r)
    => Sem (BlockCall t ': r) a -> Sem r a
runBlockCall = interpretH $ \case
    RunBlock bn vargs -> do
        blkBody :: [t] -> Sem r [t] <- sCallFunc <$> get <*> pure bn
        raise (blkBody vargs) >>= pureT
    NewBlock bn blk -> do
        ins <- getInspectorT
        f0 <- getInitialStateT
        blkInit <- bindT blk
        let bk :: [t] -> Sem r [t]
            bk t = let ft = t <$ f0 in do
                res <- blkInit ft & runBlockCall
                return $ fromJust (inspect ins res)
        modify @s (sAddFunc bn bk)
        pureT []
    Clear -> modify @s (sClearBlocks @[t] @(Sem r [t])) >>= pureT

runFunctionTable :: forall t s (r :: EffectRow) a . (
    HasFunctionTable t (Sem r t) s,
    Members '[State s] r)
    => Sem (FunctionTable t ': r) a -> Sem r a
runFunctionTable = interpretH $ \case
    AddFunc sym f -> do
        fnInit <- bindT f 
        let fFn ft = fnInit ft & runFunctionTable
        fn <- stripF fFn
        raise (modify @s (sAddFunc sym fn)) >> pureT ()
    CallFunc sym args -> do
        st <- get
        raise (sCallFunc @t @(Sem r t) st sym args) >>= pureT

readValError :: forall t s (r :: EffectRow) a . (
    HasSem t s, Members '[State s, Fail] r,
    ShowMLIR t) => [ValueId] -> Sem r a
readValError is' = do
    vtable <- useInterpSem @t
    let currentEnvStr = showMlir 1 vtable
        lookupResult = showMlir 0 $ showMlirTuple <$> lookups is' (mlirVisible vtable)
    fail $ "readVal: value not found: " ++ showMlirTuple is' ++
           "\nCurrent env: " ++ currentEnvStr ++
           "\nLookup result: " ++ lookupResult

useInterpSem :: forall t s (r :: EffectRow) . (HasSem t s, Member (State s) r) => Sem r (ScopedTable ValueId t)
useInterpSem = getSemStore <$> get

unsafeProject :: forall tV ts t . (
    t ~ MLIRTypes ts, '[tV] :<: ts, ShowMLIR t
    ) => MLIRTypes ts -> tV ()
unsafeProject v = fromMaybe
    (error $ "value read failed, got: " ++ showMlir 0 v)
    (project v)

readValU :: forall tV ts t (r :: EffectRow) . (
    t ~ MLIRTypes ts, '[tV] :<: ts, ShowMLIR t, Members '[Assignment t] r)
    => [ValueId] -> Sem r [tV ()]
readValU vis = map (unsafeProject @tV @ts) <$> readVal vis

readValS :: forall tV ts t (r :: EffectRow) . (
    t ~ MLIRTypes ts, '[tV] :<: ts, ShowMLIR t, Members '[Assignment t] r)
    => [ValueId] -> Sem r [Maybe (tV ())]
readValS vis = map (project @tV @ts) <$> readVal vis

runOpState :: (HasSem t s) =>
    (Sem r [t] -> Sem [State s, Fail] [t]) -> (Operation -> Sem r [t]) -> Operation -> s -> Either String s
runOpState interpOp opToSem o s = (run . runFail . execState s. interpOp) $ opToSem o

runMOpState :: forall s t (r :: EffectRow) .
    (HasSem t s, ShowMLIR t) =>
        (Sem r [t] -> Sem '[Assignment t, State s, Fail] [t]) ->
        (Operation -> Sem r [t]) ->
        MOperation -> s -> Either String s
runMOpState interpOp opToSem mo s =
    let sems = map opToSem (retrieve mo)
        sem = interpOp $ foldr (>>) (return []) sems
    in run . runFail . execState s . runAssignment $ sem

-- weaveTup :: Monoid w => (Sem (State s ': r) a -> Sem r b) -> Sem (State s ': r) (w, a) -> Sem r (w, b)
-- weaveTup h swa = IS THIS FUNCTION EVEN POSSIBLE? -- fmap (mempty, ) <$> h (snd <$> swa)

runMOpStateWriter :: forall w t s (r :: EffectRow) .
    (
        HasFunctionTable [t] (Sem (FunctionEffects w t s) [t]) s, 
        HasBlockCalls [t] (Sem (BlockCallEffects w s) [t]) s, 
        Scoping s, HasSem t s,
        ShowMLIR t, Monoid w
    ) =>
        (Sem r [t] -> Sem (BaseEffects w t s) [t]) ->
        (Operation -> Sem r [t]) ->
        MOperation -> s -> Either String (w, s)
runMOpStateWriter interpOp opToSem mo s =
    let sems = map opToSem (retrieve mo)
        sem = interpOp $ foldr (>>) (return []) sems
    in run . runFail . runWriter . execState s 
     . runBlockCall @t @s 
     . runScope . runAssignment
     . runFunctionTable @[t] @s $ sem

failSem :: Member Fail r => Operation -> Sem r [t]
failSem = const $ fail "unsupported semantics."

tmpValue :: Value -> Value
tmpValue (MkVal vt (MkId vid)) = MkVal vt (MkId (vid + 100000000))