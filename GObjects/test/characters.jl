using Test, GObjects

@testset "characters" begin

@test GObjects.G_.unichar_toupper('é') === 'É'
@test GObjects.G_.unichar_toupper(0x61) === 'A'
@test GObjects.G_.unichar_isdigit('7')
@test !GObjects.G_.unichar_isdigit('x')
@test GObjects.G_.unichar_decompose('é') == (true, 'e', '\u0301')
@test GObjects.G_.unichar_compose('e', '\u0301') == (true, 'é')
@test GObjects.G_.utf8_get_char("λx") === 'λ'

end
