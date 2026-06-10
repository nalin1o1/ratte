module {
    func.func private @printMemrefI64(tensor<*xi64>)
    func.func private @printMemrefI32(tensor<*xi32>)
    func.func private @printMemrefF64(tensor<*xf64>)
    func.func private @printMemrefF32(tensor<*xf32>)
    func.func @main() {
        %cst = arith.constant dense<14> : tensor<1xi64>
        %cst_0 = arith.constant dense<15> : tensor<1xi64>
        %cst_1 = arith.constant dense<[[[-1], [-2], [10]]]> : tensor<1x3x1xi64>
        %0:2 = linalg.generic {
            indexing_maps = [
                // iteration space:
                // d0 -> [0, 0]
                // d1 -> [0, 2]
                affine_map<(d0, d1) -> (d0)>,
                affine_map<(d0, d1) -> (d0)>,
                affine_map<(d0, d1) -> (d0, d1, d0)>], 
            iterator_types = ["reduction", "reduction"]} 
        ins(%cst : tensor<1xi64>) outs(%cst_0, %cst_1 : tensor<1xi64>, tensor<1x3x1xi64>) {
        ^bb0(%in: i64, %out: i64, %out_3: i64):
            // %in=14, %out=15, %out_3=-1 -> %1=-1; expected: %0#0[0]=-1, %0#1[0,0,0]=15
            // %in=14, %out=15, %out_3=-2 -> %1=-2; expected: %0#0[0]=-2, %0#1[0,1,0]=15
            // %in=14, %out=15, %out_3=10 -> %1=10; expected: %0#0[0]=10, %0#1[0,2,0]=15
            %1 = arith.minsi %out_3, %out_3 : i64
            linalg.yield %1, %out : i64, i64
        } -> (tensor<1xi64>, tensor<1x3x1xi64>)
        vector.print str "%0#0="
        %cast = tensor.cast %0#0 : tensor<1xi64> to tensor<*xi64>
        // expect: [10]
        call @printMemrefI64(%cast) : (tensor<*xi64>) -> () 
        vector.print str "%0#1="
        %cast_2 = tensor.cast %0#1 : tensor<1x3x1xi64> to tensor<*xi64> 
        // expect: [[[15], [15], [15]]]
        // actual: [[[15], [-1], [-2]]]
        call @printMemrefI64(%cast_2) : (tensor<*xi64>) -> () 
        return
    }
}