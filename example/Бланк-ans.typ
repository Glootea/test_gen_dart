#let question-images(imageContent, relativeWidths, readPath) = {
  if imageContent == none {
    return none
  }

  let imageContent = imageContent.at("image")
  if type(imageContent) == str {
    image(readPath(imageContent))
    linebreak()
  } else if type(imageContent) == array {
    let pageWidthWithMargins = page.width - page.margin.left
    let widths = relativeWidths.map(w => w * 100% * pageWidthWithMargins)

    let currentLine = ()
    let currentLineWidth = ()
    let accWidth = 0%
    for (i, img) in imageContent.enumerate() {
      let width = widths.at(i)

      if accWidth + width >= pageWidthWithMargins {
        grid(
          columns: currentLineWidth,
          ..currentLine
        )
        accWidth = 0%
        linebreak()
        currentLine = ()
        currentLineWidth = ()
      }
      currentLine.push(grid.cell(
        image(readPath(img), width: width, fit: "stretch"),
      ))
      currentLineWidth.push(width)
      accWidth += width
    }
    if currentLineWidth.len() > 0 {
      grid(
        columns: currentLineWidth,
        ..currentLine
      )
    }
  } else {
    assert(false, message: "Unknown image content type: " + str(type(imageContent)))
  }
}

#let variant-header(number) = [
  #(number)Вар  Класс #h(5em) ФИО
  #linebreak()
]

#let question(number, task, show-link: false, read-path: path) = {
  context [
    #number:
    #if task.text != "" {
      text(task.text)
    } else if task.compact {
      v(-1em)
    }
    #if task.image != none {
      question-images((image: task.image), task.widths, read-path)
    }
  ]
  linebreak()
  if show-link and task.link != none {
    text("Ссылка: " + task.link, blue)
    linebreak()
  }
}

#let answer-table(number, tasks) = {
  linebreak()
  context text("Ответы на вариант " + str(number), size: text.size * 1.5, red)
  let data = tasks.enumerate(start: 1).map(((index, task)) => ([#index], [#task.answer])).join()
  table(
    ..data,
    columns: (auto, 5fr),
    fill: (x, y) => if calc.rem(y, 2) == 0 { gray.transparentize(70%) },
  )
}

#let answer-form(tasks, columns: 1, filled: false) = {
  let count = calc.min(columns, tasks.len())
  let cells = tasks.enumerate(start: 1).map(((index, task)) => (
    [#index:], if filled { [#task.answer] } else { [] },
  )).join()
  table(columns: (auto, 1fr) * count, inset: 5pt, ..cells)
}

#let variant(number, tasks, answers: false, links: false, answer-columns: 0, read-path: path) = {
  variant-header(number)
  for (index, task) in tasks.enumerate(start: 1) {
    question(index, task, show-link: links, read-path: read-path)
  }
  if answer-columns > 0 {
    answer-form(tasks, columns: answer-columns, filled: answers)
  } else if answers { answer-table(number, tasks) }
}

#let vertical-margin = 0.2cm
#let cut-margin = 7pt

#let page-usage() = block(height: 0pt, spacing: 0pt)[
  #context {
    let pos = here().position()
    let height = page.height - 2 * vertical-margin
    let used = pos.page - 1 + (pos.y - vertical-margin) / height
    [#metadata(used) <usage>]
  }
]

#let report(variants, answers: false, links: false, multipage: false,
  probe: false, answer-columns: 0, read-path: path) = {
  set page(margin: (top: vertical-margin, bottom: vertical-margin, left: 0.5cm))
  for item in variants {
    let body = variant(item.number, item.tasks,
      answers: answers, links: links, answer-columns: answer-columns, read-path: read-path)
    if not multipage and not probe and item.number > 1 {
      let cut = context {
        if here().position().y > vertical-margin + 0.1pt {
          place(top + left, dy: -cut-margin,
            line(length: 100%, stroke: (paint: gray, thickness: 0.5pt, dash: "dashed")))
        }
      }
      body = cut + body
    }
    // Внутренний отступ входит и в измерение, и в итоговую высоту.
    let options = if not multipage {
      (spacing: 0pt, inset: (bottom: 2 * cut-margin))
    } else { (:) }
    let content = block(..options, breakable: multipage, body)
    if probe and not multipage {
      layout(size => context {
        let used = measure(content, width: size.width).height / size.height
        [#metadata(used) <usage>]
      })
    } else {
      content
      if probe { page-usage() }
      else if multipage and item.number != variants.last().number { pagebreak() }
    }
  }
}

#set text(size: 10.0pt)
#let variants = json(bytes("[{\"number\":1,\"tasks\":[{\"text\":\"Запишите число 18 в двоичной системе.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"10010\",\"link\":null},{\"text\":\"Запишите число 25 в двоичной системе.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"11001\",\"link\":null}]},{\"number\":2,\"tasks\":[{\"text\":\"Запишите число 31 в двоичной системе.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"11111\",\"link\":null},{\"text\":\"Переведите 1101 из двоичной системы в десятичную.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"13\",\"link\":null}]},{\"number\":3,\"tasks\":[{\"text\":\"Запишите число 18 в двоичной системе.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"10010\",\"link\":null},{\"text\":\"Переведите 1011 из двоичной системы в десятичную.\",\"compact\":false,\"image\":null,\"widths\":null,\"answer\":\"11\",\"link\":null}]}]"))
#report(variants, answers: true, links: false, multipage: false, probe: false, answer-columns: 2)
