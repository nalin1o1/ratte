"builtin.module"() ({
    "func.func"() ({}) {sym_name="printMemrefI64", function_type=(tensor<*xi64>) -> (), sym_visibility="private"} : () -> ()
    "func.func"() ({}) {sym_name="printMemrefI32", function_type=(tensor<*xi32>) -> (), sym_visibility="private"} : () -> ()
    "func.func"() ({}) {sym_name="printMemrefF64", function_type=(tensor<*xf64>) -> (), sym_visibility="private"} : () -> ()
    "func.func"() ({}) {sym_name="printMemrefF32", function_type=(tensor<*xf32>) -> (), sym_visibility="private"} : () -> ()
    "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
        %1 = "arith.constant"() {value=dense<[-1]> : tensor<1xi64>} : () -> (tensor<1xi64>)
        %10 = "arith.constant"() {value=dense<[[9]]> : tensor<1x1xi64>} : () -> (tensor<1x1xi64>)
        %22 = "arith.constant"() {value=dense<[[-23,-8,25],[20,16,4],[-2,-23,21]]> : tensor<3x3xi64>} : () -> (tensor<3x3xi64>)
        %68 = "arith.constant"() {value=dense<[[[12,-6,30]],[[-17,-9,6]],[[-17,-6,-10]]]> : tensor<3x1x3xi64>} : () -> (tensor<3x1x3xi64>)
        %336 = "linalg.generic"(%10, %1, %22, %68) <{
                indexing_maps=[
                    affine_map<(d0, d1, d2) -> (d0, d2)>, 
                    affine_map<(d0, d1, d2) -> (d2)>, 
                    affine_map<(d0, d1, d2) -> (d1, d1)>, 
                    affine_map<(d0, d1, d2) -> (d1, d0, d1)>],
                iterator_types = [#linalg.iterator_type<reduction>, #linalg.iterator_type<reduction>, #linalg.iterator_type<parallel>], 
                operandSegmentSizes = array<i32: 3, 1>
            }> ({
            ^gbb0(%337 : i64, %338 : i64, %339 : i64, %340 : i64): 
                %341 = "arith.ori"(%338, %337) : (i64, i64) -> (i64)
                %342 = "arith.andi"(%341, %340) : (i64, i64) -> (i64)
                "linalg.yield"(%337) : (i64) -> ()
            }) : (tensor<1x1xi64>, tensor<1xi64>, tensor<3x3xi64>, tensor<3x1x3xi64>) -> (tensor<3x1x3xi64>)
        "vector.print"() {stringLiteral="%336="} : () -> ()
        %999 = "tensor.cast"(%336) : (tensor<3x1x3xi64>) -> (tensor<*xi64>)
        "func.call"(%999) {callee=@printMemrefI64} : (tensor<*xi64>) -> ()
        "func.return"() : () -> ()
    }) : () -> ()
}) : () -> ()