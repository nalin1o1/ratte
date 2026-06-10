{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Distribution where

import MLIRGen

roughDiv :: Int -> Int -> Int
roughDiv a b = round $ fromIntegral a / (fromIntegral b :: Double)

uniform :: [MLIRGen s a] -> Int -> MLIRGen s [a]
uniform oprs n
    | n > 0 = do
        op <- oneOfM oprs
        rest <- uniform oprs (n-1)
        return $ op : rest
    | otherwise = return []

-- failure (  1/lmbda): choose failure arg
-- success (1-1/lmbda): choose `one of` success args
applyGeomWeights :: a -> [a] -> Int -> [(Int, a)]
applyGeomWeights failCase succCases lmbda =
    let k = length succCases
    in (k, failCase) : [(lmbda - 1, s) | s <- succCases]

geometric :: Eq a => a -> [MLIRGen s a] -> Int -> MLIRGen s [a]
geometric (end :: a) (choices :: [MLIRGen s a]) n = do
    chosen <- frequencyM geomDistrib
    if chosen == end
        then return []
        else do
            rest <- geometric end choices n
            return (chosen : rest)
    where
        geomDistrib :: [(Int, MLIRGen s a)]
        geomDistrib = applyGeomWeights (return end) choices n