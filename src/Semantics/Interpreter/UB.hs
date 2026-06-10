{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.Interpreter.UB where

import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Data.Sum
import AstPrinting
import Semantics.Interpreter.Vector
import Polysemy
import Ast
import Polysemy.Fail
import Data.Functor.Classes

type Failable a = Either String a

class Poisonable a where
    poison :: a
    isPoison :: a -> Bool

data Poison a = P 
    deriving (Show, Eq, Ord)

instance Eq1 Poison where
    liftEq _ _ _ = True

propagatePoison :: forall ts t (r :: EffectRow).
    (t ~ MLIRTypes ts, ShowMLIR t, Poisonable t, Members '[Assignment t, Fail] r)
    => [Result] -> [ValueId] -> Sem r [t] -> Sem r [t]
propagatePoison ress is c = do
    vs :: [MLIRTypes ts] <- readVal is
    if any isPoison vs then
        ress ^:=* replicate (length ress) poison
    else
        c -- can also pass vs to c, this saves an unpacking

propagatePoisonH :: forall ts t (r :: EffectRow) (e :: Effect) m f.
    (Functor f, Monad m, t ~ MLIRTypes ts, ShowMLIR t, Poisonable t, Members '[Assignment t, Fail] r)
    => [Result] -> [ValueId] -> Sem (WithTactics e f m r) (f [t]) -> Sem (WithTactics e f m r) (f [t])
propagatePoisonH ress is c = do
    vs :: [MLIRTypes ts] <- readVal is
    if any isPoison vs then
        ress ^:=* replicate (length ress) poison >>= pureT
    else
        c -- can also pass vs to c, this saves an unpacking

fromNullable :: forall tX ts. '[Poison, tX] :<: ts =>
    Maybe (tX ()) -> MLIRTypes ts
fromNullable mv = case mv of 
    Just v -> inject @tX @ts v
    Nothing -> inject @Poison @ts P

instance ShowMLIR (Poison a) where
    showMlir _ _ = "poison"

instance Printable (Poison a) where
    printVal _ = "poison"

instance ('[Poison] :<: ts) => Poisonable (MLIRTypes ts) where
    poison = inject P
    isPoison v = case project v of
        Just P -> True
        Nothing -> False

instance PartialOrder (Poison ()) where
    comparable :: Poison () -> Poison () -> Bool
    comparable _ _ = True

    (#<=) :: Poison () -> Poison () -> Bool
    _ #<= _ = True

instance Lattice (Poison ()) where
    meet :: Poison () -> Poison () -> Poison ()
    meet _ _ = P

    join :: Poison () -> Poison () -> Poison ()
    join _ _ = P