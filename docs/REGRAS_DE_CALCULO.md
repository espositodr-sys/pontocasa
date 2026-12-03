# Regras de cálculo da jornada

Como o PontoCasa apura as horas. Todas as regras estão em
`PontoCasaCore/Sources/PontoCasaCore/JornadaCalculator.swift` e têm testes em
`PontoCasaCore/Tests/PontoCasaCoreTests/JornadaCalculatorTests.swift`.

> Os parâmetros seguem a Lei Complementar 150/2015 e, onde ela é omissa, a CLT (aplicação subsidiária,
> art. 19 da LC 150). **Não é uma consultoria jurídica**: confira com a sua contabilidade.

## Jornadas

- Uma jornada vai da **entrada** até a **saída** e pertence ao dia da entrada, mesmo que passe da meia-noite.
- O tempo entre "início" e "fim" do intervalo conta como intervalo; o resto, como trabalho.
- **Nenhum horário é inventado.** Se falta uma marcação (por exemplo, a saída), só os trechos fechados são contados
  e o dia fica como *incompleto* até ser feito um ajuste justificado.
- Marcações iguais repetidas em até 2 minutos são tratadas como duplicadas e desconsideradas no cálculo
  (o registro original continua guardado).
- Uma jornada sem saída é considerada *em andamento* por até 16 horas após a última marcação.

## Horas do dia

| Item | Regra |
| --- | --- |
| Previstas | Carga diária do contrato vigente na data. Zero em feriados, no dia de descanso, em dias fora da escala e em ocorrências que dispensam o trabalho (férias, folga, feriado lançado, falta justificada, atestado, licença, afastamento). |
| Tolerância | Variações de até **10 minutos no dia** não geram excedente nem débito; atrasos e saídas antecipadas de até **5 minutos** não são apontados (CLT, art. 58, §1º). |
| Noturnas | Trabalho entre **22h e 5h**. Cada hora noturna vale 52min30s, então os minutos noturnos ganham um acréscimo de 1/7 (7 horas de relógio = 8 horas). O previsto do contrato também recebe esse acréscimo quando o horário contratual é noturno. O adicional mínimo de 20% deve ser pago sobre essas horas. |
| Excedentes | Horas acima do previsto no dia. Trabalho em dia fora da escala (ex.: sábado de folga) é todo excedente. Alerta quando passam de 2 horas no dia (LC 150, art. 2º). |
| Não trabalhadas | Horas abaixo do previsto em dia com jornada completa. Dias incompletos não geram débito. |
| Domingo e feriado | Horas trabalhadas no dia de descanso semanal ou em feriado ficam em linha própria (pagamento em dobro se não compensadas, LC 150, art. 2º, §8º) e não são somadas às extras comuns. |
| Intervalo | Em jornadas acima de 6 horas, intervalo mínimo de **1 hora**, ou **30 minutos** com acordo escrito. A parte não usufruída é apontada. Alerta para intervalo acima de 2 horas sem acordo. |
| Entre jornadas | Alerta quando o descanso entre o fim de uma jornada e o início da seguinte é menor que **11 horas**. |

## Dias sem marcação

Um dia previsto sem nenhuma marcação aparece como **sem registro (pendência)**, nunca como falta.
Falta injustificada só existe quando o empregador a registra em *Ocorrências*.

## Semana e mês

- Semana de **segunda a domingo**. Horas acima de **44 na semana** viram extra apenas na parte que ainda não foi
  contada como excedente diário, para não haver duplicidade. Cada semana é atribuída ao mês em que termina.
- **Sem acordo de compensação:** todas as horas excedentes do mês são devidas como extras (adicional mínimo de 50%).
- **Com acordo de compensação ou banco de horas** (LC 150, art. 2º, §5º): das primeiras **40 horas** excedentes do mês
  descontam-se as horas não trabalhadas no mês, e o restante é pago; o que passar de 40 horas vai para o banco de horas,
  a ser compensado em até 1 ano.

## Feriados

Os nacionais são automáticos (Confraternização, Paixão de Cristo, Tiradentes, Trabalho, Independência, Aparecida,
Finados, Proclamação da República, Consciência Negra a partir de 2024 e Natal). Estaduais e municipais, inclusive
Carnaval e Corpus Christi quando forem feriado na sua cidade, são cadastrados na área administrativa.
