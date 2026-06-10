{-# OPTIONS_GHC -Wno-orphans #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE DeriveDataTypeable #-}
{-# LANGUAGE RecordWildCards #-}

module Main where

import GenLib hiding (name)

-- quickcheck tests
import Test.QuickCheck
import System.IO

import System.Console.CmdArgs

data FuzzerType = Arith | LinAlg | LinAlgGeneric | Tensor | ArithSem deriving (Show, Data, Typeable)
data ExecutionMode = Prod | Debug deriving (Eq, Show, Data, Typeable)

data FuzzerArgs = MkFuzzerArgs {
    progSize :: Int,
    dialect :: FuzzerType,
    mode :: ExecutionMode
    } deriving (Show, Data, Typeable)

fuzzerArgs :: Mode (CmdArgs FuzzerArgs)
fuzzerArgs = cmdArgsMode $ MkFuzzerArgs {
    progSize = 500 &= name "size" &= name "n" &= help "Controls size of programs generated (not exact size)",
    dialect = LinAlg &= help "Which dialect to use",
    mode = Prod &= help "Debug mode"
    }
    &= summary "mlir-quickcheck: composable fuzzers for MLIR" 

runFuzzer :: ExecutionMode -> s -> MLIRGen s MOperation -> IO (MOperation, s)
runFuzzer m initContext g = Test.QuickCheck.generate $ execMLIRGen g (initGenParams (m==Debug)) initContext

main :: IO ()
main = do
    MkFuzzerArgs {..} <- cmdArgsRun fuzzerArgs
    hPutStrLn stderr $ "Generating random program (size=" ++ show progSize ++ ") using the " ++ show dialect ++ " dialect"
    (Single prog, ctx) <- case dialect of
        Arith -> runFuzzer mode initGenContext $ genArithModule progSize
        LinAlg -> runFuzzer mode initGenContext $ genLinAlgModule progSize
        LinAlgGeneric -> runFuzzer mode initGenContext $ genLinAlgGenericModule progSize
        Tensor -> runFuzzer mode initGenContext $ genTensorModule progSize
        ArithSem -> runFuzzer mode initGenContext $ genArithSemModule progSize
    putStrLn $ showMlir 0 prog
    putStrLn "--== Expected output:"
    let ostream = readStream ctx
    mapM_ putStr ostream
    putStrLn "--== End of output."